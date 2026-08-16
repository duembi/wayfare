import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// [LocationPort]'un somut implementasyonu.
final locationPortProvider = Provider<LocationPort>((ref) {
  return const GeolocatorLocationAdapter();
});

/// Konum izni akışının durumu (rationale → izin iste → gerekirse ayarlara
/// yönlendir). `AsyncData(null)`, henüz hiç kontrol edilmediği anlamına
/// gelir — `LocationPermissionScreen` `checkPermission` ile başlatır.
final locationPermissionControllerProvider =
    NotifierProvider<
      LocationPermissionController,
      AsyncValue<LocationPermissionStatus?>
    >(LocationPermissionController.new);

/// bkz. [locationPermissionControllerProvider].
final class LocationPermissionController
    extends Notifier<AsyncValue<LocationPermissionStatus?>> {
  @override
  AsyncValue<LocationPermissionStatus?> build() => const AsyncData(null);

  /// Kullanıcıya sormadan mevcut izin durumunu kontrol eder.
  Future<void> checkPermission() async {
    state = const AsyncLoading();
    final status = await ref.read(locationPortProvider).checkPermission();
    state = AsyncData(status);
  }

  /// OS'un izin diyaloğunu tetikler.
  Future<void> requestPermission() async {
    state = const AsyncLoading();
    final status = await ref.read(locationPortProvider).requestPermission();
    state = AsyncData(status);
  }

  /// Uygulama ayarlarını açar (izin kalıcı reddedildiğinde).
  Future<void> openAppSettings() async {
    await ref.read(locationPortProvider).openAppSettings();
  }

  /// Cihazın konum servisi ayarlarını açar (GPS kapalıyken).
  Future<void> openLocationSettings() async {
    await ref.read(locationPortProvider).openLocationSettings();
  }
}
