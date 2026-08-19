import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/features/navigation/application/navigation_providers.dart';
import 'package:routes/features/navigation/presentation/navigation_screen.dart';
import 'package:routes/l10n/app_localizations.dart';

/// [BackgroundLocationPort]'un boş akışlı, no-op sahte implementasyonu —
/// `setFixedState` ile `NavState`'i doğrudan atayan testler (bu dosyanın
/// çoğunluğu) `start()`'ı hiç ÇAĞIRMADIĞINDAN gerçek bir konum akışına
/// ihtiyaç duymaz, sadece `NavigationController.build()`'un ihtiyaç
/// duyabileceği bir provider örneği gerekir.
final class _NoOpBackgroundLocationPort implements BackgroundLocationPort {
  @override
  Stream<LatLng> positionStream({
    BackgroundLocationConfig config = const BackgroundLocationConfig(),
  }) => const Stream.empty();

  @override
  Future<BackgroundLocationPermissionStatus> requestPermission() async =>
      const BackgroundLocationPermissionDenied();

  @override
  Future<BackgroundLocationPermissionStatus> checkPermission() =>
      throw UnimplementedError();

  @override
  Future<bool> openAppSettings() => throw UnimplementedError();

  @override
  Future<bool> openLocationSettings() => throw UnimplementedError();
}

/// Gerçekten kontrol edilebilir bir akış taşıyan sahte
/// [BackgroundLocationPort] — "izi GERÇEKTEN biriktir, `NavArrived`'a
/// GERÇEKTEN `start()` üzerinden ulaş" senaryosunu (GPX dışa aktarma
/// düğmesi + rota kapsama oranı testleri) sürmek için.
final class _ControllableBackgroundLocationPort
    implements BackgroundLocationPort {
  _ControllableBackgroundLocationPort(this._stream);

  final Stream<LatLng> _stream;

  @override
  Stream<LatLng> positionStream({
    BackgroundLocationConfig config = const BackgroundLocationConfig(),
  }) => _stream;

  @override
  Future<BackgroundLocationPermissionStatus> requestPermission() async =>
      const BackgroundLocationPermissionDenied();

  @override
  Future<BackgroundLocationPermissionStatus> checkPermission() =>
      throw UnimplementedError();

  @override
  Future<bool> openAppSettings() => throw UnimplementedError();

  @override
  Future<bool> openLocationSettings() => throw UnimplementedError();
}

final class _NoOpTtsPort implements TtsPort {
  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> setLanguage(String languageCode) async {}

  @override
  Future<void> stop() async {}
}

ProviderContainer _buildContainer() {
  return ProviderContainer(
    overrides: [
      backgroundLocationPortProvider.overrideWithValue(
        _NoOpBackgroundLocationPort(),
      ),
      ttsPortProvider.overrideWithValue(_NoOpTtsPort()),
    ],
  );
}

Widget _wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(
      // Metin tabanlı assertion'lar locale'e bağımlı olmasın diye açıkça
      // sabitleniyor (bkz. `widget_test.dart`'taki aynı gerekçe).
      locale: Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: NavigationScreen(),
    ),
  );
}

void main() {
  // Ekvator boyunca düz bir hat — bkz. `nav_reducer_test.dart`'taki aynı
  // gerekçe.
  const start = LatLng(latitude: 0, longitude: 0);
  const end = LatLng(latitude: 0, longitude: 0.002);
  final totalLengthM = distanceMeters(start, end);

  RoutePlan buildPlan() => RoutePlan(
    segments: [
      RouteSegment(
        polyline: const [start, end],
        distanceM: totalLengthM,
        durationS: 150,
        maneuvers: [
          Maneuver(
            instruction: 'Sağa dönün',
            type: ManeuverType.right,
            distanceM: totalLengthM,
            durationS: 150,
          ),
        ],
      ),
    ],
    totalDistanceM: totalLengthM,
    totalDurationS: 150,
    elevationGainM: 12,
  );

  // `NavigationController.state`'i doğrudan bu SABİT değere ayarlar —
  // Riverpod'un `Notifier.state`'i tam olarak bu amaçla `@visibleForTesting`
  // işaretli (bkz. `notifier_provider.dart` kaynağı): ekranın "verilen
  // NavState'e göre doğru görünümü seçiyor mu" sorusunu, gerçek konum/TTS
  // akışından (o akış `navigation_controller_test.dart`'ın konusu) TAMAMEN
  // bağımsız sınamak için.
  void setFixedState(ProviderContainer container, NavState fixed) {
    container.read(navigationControllerProvider.notifier).state = fixed;
  }

  testWidgets('NavIdle: boşta mesajı gösterir, iptal düğmesi yok', (
    tester,
  ) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Aktif navigasyon yok'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('NavPlanning: yükleniyor göstergesi', (tester) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(container, const NavPlanning());
    await tester.pumpWidget(_wrap(container));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('NavActive: manevra talimatı + kalan mesafe', (tester) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(container, NavActive(buildPlan(), 0, 42));
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Sağa dönün'), findsOneWidget);
    expect(find.text('42 m'), findsOneWidget);
  });

  testWidgets('NavRerouting: yeniden hesaplama göstergesi', (tester) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(container, NavRerouting(buildPlan()));
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Yeniden rota hesaplanıyor…'), findsOneWidget);
  });

  testWidgets('NavOffRoute: rota dışı banner', (tester) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(
      container,
      NavOffRoute(
        plan: buildPlan(),
        currentManeuverIndex: 0,
        since: Duration.zero,
      ),
    );
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Rota dışına çıktınız'), findsOneWidget);
  });

  testWidgets('NavArrived: varış özeti (mesafe/süre/tırmanış), iptal yok', (
    tester,
  ) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    const summary = NavCompletionSummary(
      distanceM: 1200,
      durationS: 900,
      elevationGainM: 30,
    );
    setFixedState(container, const NavArrived(summary));
    await tester.pumpWidget(_wrap(container));

    expect(find.text('Hedefe ulaştınız'), findsOneWidget);
    expect(find.text('1.2 km'), findsOneWidget);
    expect(find.text('15 dk'), findsOneWidget);
    expect(find.text('30 m'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets(
    'NavArrived: GPX dışa aktarma düğmesi var; iz BOŞKEN (start() hiç '
    'çağrılmadı) rota kapsama metni gösterilmez, dokunulunca boş-iz '
    'mesajı çıkar',
    (tester) async {
      final container = _buildContainer();
      addTearDown(container.dispose);
      const summary = NavCompletionSummary(
        distanceM: 1200,
        durationS: 900,
        elevationGainM: 30,
      );
      setFixedState(container, const NavArrived(summary));
      await tester.pumpWidget(_wrap(container));

      expect(find.text('İzi GPX olarak kaydet/paylaş'), findsOneWidget);
      // start() hiç çağrılmadığından currentPlan `null` — kapsama oranı
      // hesaplanamaz, metin hiç render edilmemeli.
      expect(find.textContaining('takip ettin'), findsNothing);

      await tester.tap(find.text('İzi GPX olarak kaydet/paylaş'));
      await tester.pump();

      expect(find.text('Paylaşılacak bir iz kaydı yok.'), findsOneWidget);
    },
  );

  testWidgets(
    'NavArrived: GERÇEK start() + tick akışıyla biriken iz üzerinden '
    'rota kapsama oranı doğru gösterilir',
    (tester) async {
      final positionController = StreamController<LatLng>.broadcast();
      addTearDown(positionController.close);
      final container = ProviderContainer(
        overrides: [
          backgroundLocationPortProvider.overrideWithValue(
            _ControllableBackgroundLocationPort(positionController.stream),
          ),
          ttsPortProvider.overrideWithValue(_NoOpTtsPort()),
        ],
      );
      addTearDown(container.dispose);

      final plan = buildPlan();
      await container
          .read(navigationControllerProvider.notifier)
          .start(plan, mode: TravelMode.walk);
      // Rota üzerinde, varış eşiğinin içinde TEK bir nokta -> iz tamamen
      // rotada -> %100 kapsama.
      positionController.add(
        LatLng(latitude: 0, longitude: end.longitude * 0.999),
      );
      // `pumpEventQueue()` (package:test'in generic mikrotask/timer
      // temizleyicisi) BİLEREK kullanılmıyor — `TestWidgetsFlutterBinding`
      // zone'u içinde bu makinede/ortamda GERÇEKTEN kilitlendiği
      // GÖZLEMLENDİ (minimal bir repro ile doğrulandı: sadece bir
      // broadcast `StreamController.add()` + `pumpEventQueue()`, hiçbir
      // uygulama kodu olmadan bile aynı şekilde asılı kalıyor). Flutter'ın
      // KENDİ mikrotask/timer temizleyicisi `tester.pump()` burada güvenli
      // ve yeterli — broadcast stream'in `.listen()` bildirimini (bir
      // mikrotask) akıtmak için `pumpWidget`'a ihtiyaç YOK.
      await tester.pump();
      expect(container.read(navigationControllerProvider), isA<NavArrived>());

      await tester.pumpWidget(_wrap(container));
      await tester.pump();

      expect(find.text("Rotanın 100%'ini takip ettin"), findsOneWidget);

      // Butona GERÇEKTEN dokunup `SharePlus.instance.share()`'ı
      // tetiklemek burada BİLEREK yapılmıyor — `route_editor_screen.dart`
      // `_exportGpx`'inin AYNI deseni (bkz. o dosyanın doc'u) için
      // `route_editor_screen_test.dart` de bu gerçek platform kanalı
      // çağrısını hiç tetiklemiyor: `share_plus`'ın method channel'ı
      // (+ olası `path_provider` bağımlılığı) widget testlerinde mock'lı
      // değil, gerçek çağrı bu makinede dakikalarca asılı kalıp testi
      // timeout'a düşürüyor. Bu testin amacı zaten yukarıdaki kapsama
      // oranı assertion'ı — düğmenin varlığı ayrı bir testte
      // (`find.text('İzi GPX olarak kaydet/paylaş')`, boş-iz senaryosu)
      // zaten doğrulanıyor.
    },
  );

  testWidgets("iptal düğmesi gerçek cancel() üzerinden NavIdle'a döndürür", (
    tester,
  ) async {
    final container = _buildContainer();
    addTearDown(container.dispose);
    setFixedState(container, NavActive(buildPlan(), 0, 42));
    await tester.pumpWidget(_wrap(container));

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();

    expect(find.text('Aktif navigasyon yok'), findsOneWidget);
  });
}
