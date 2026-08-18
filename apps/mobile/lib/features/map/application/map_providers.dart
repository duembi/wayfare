import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibreMapController;
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/features/map/data/camera_position_repository.dart';

/// Uygulama Türkiye odaklı olduğu için varsayılan başlangıç kamerası
/// İstanbul — gerçek konum/kaydedilmiş kamera gelene kadarki placeholder.
const CameraPosition defaultCameraPosition = CameraPosition(
  target: LatLng(latitude: 41.0082, longitude: 28.9784),
  zoom: 10,
);

/// bkz. [CameraPositionRepository].
final cameraPositionRepositoryProvider = Provider<CameraPositionRepository>((
  ref,
) {
  return CameraPositionRepository(ref.watch(sharedPreferencesProvider));
});

/// `MapLibreMapController`, harita widget'ının `onMapCreated` callback'i
/// çağrılana kadar mevcut değil — bu yüzden bir port/adapter değil, ham
/// bir state notifier. Widget bunu `onMapCreated`'de
/// `MapControllerNotifier.controller` setter'ıyla atar. Riverpod 3'te
/// `StateProvider` public API'den kaldırıldığı için (hâlâ `legacy/`
/// altında var ama export edilmiyor — denendi, doğrulandı) burada da
/// elle yazılmış bir `Notifier` kullanılıyor.
final mapControllerProvider =
    NotifierProvider<MapControllerNotifier, MapLibreMapController?>(
      MapControllerNotifier.new,
    );

/// bkz. [mapControllerProvider].
final class MapControllerNotifier extends Notifier<MapLibreMapController?> {
  @override
  MapLibreMapController? build() => null;

  /// Şu anki controller; harita henüz oluşturulmadıysa `null`.
  MapLibreMapController? get controller => state;

  /// Harita oluşturulduğunda `onMapCreated` callback'inden atanır.
  set controller(MapLibreMapController value) => state = value;
}

/// Controller henüz kurulmadıysa `null` döner.
final mapPortProvider = Provider<MapPort?>((ref) {
  final controller = ref.watch(mapControllerProvider);
  if (controller == null) return null;
  return MapLibreAdapter(controller);
});

/// [HeadingPort]'un somut implementasyonu — bkz. `locationPortProvider`
/// (features/location/application/location_providers.dart), aynı desen.
final headingPortProvider = Provider<HeadingPort>((ref) {
  return const FlutterCompassHeadingAdapter();
});

/// Ham pusula okumalarını (`HeadingPort.headingStream()`) tek, paylaşılan bir
/// [HeadingSmoother] üzerinden geçirip yumuşatılmış yön (derece) yayınlar.
///
/// `autoDispose`: kasıtlı. Harita ekranı bunu SADECE "yön takibi" açıkken
/// dinler (`MapScreen._followHeading`) — bkz. CLAUDE.md kural 4, harita
/// widget'ı bu provider'ı `watch` ETMEZ, sadece `ref.listen` ile imperatif
/// tepki verir. Takip kapalıyken (varsayılan) hiçbir dinleyici kalmaz,
/// provider dispose olur ve pusula donanımının dinlenmesi durur — bunu
/// `autoDispose` olmadan (kalıcı bir provider) yapsaydık, kullanıcı takibi
/// hiç açmasa bile bu ekrana her girişte pusula sensörü boşuna dinlenmeye
/// devam ederdi (pil maliyeti).
final StreamProvider<double> smoothedHeadingProvider =
    StreamProvider.autoDispose<double>((ref) {
      final smoother = HeadingSmoother();
      return ref
          .watch(headingPortProvider)
          .headingStream()
          .map((heading) => smoother.add(heading.degrees));
    });
