import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// [BackgroundLocationPort]'un `geolocator` implementasyonu (Faz 3).
///
/// `GeolocatorLocationAdapter`'dan (foreground-only, bkz.
/// `geolocator_location_adapter.dart`) farkı: "her zaman" (always) izni
/// varsa Android'de `AndroidSettings.foregroundNotificationConfig` ile bir
/// foreground service + kalıcı bildirim başlatır, iOS'ta
/// `AppleSettings.allowBackgroundLocationUpdates` ile arka planda
/// güncelleme almaya devam eder. "Her zaman" izni yoksa/reddedildiyse ASLA
/// hata fırlatmaz — sessizce foreground-only ayarlara döner (bkz.
/// docs/01_MIMARI_VE_TEKNOLOJI.md "Store onayı uyarısı": bu fallback
/// zorunlu, "her zaman" izni HİÇBİR ZAMAN sert bir gereksinim olamaz).
///
/// Platform seçimi `geolocator`'ın kendi README'sinde önerilen
/// `defaultTargetPlatform` deseniyle yapılıyor ("Platform specific location
/// settings" bölümü) — `AndroidSettings`/`AppleSettings`/
/// `ForegroundNotificationConfig`/`ActivityType` tipleri
/// `package:geolocator/geolocator.dart` tarafından
/// `geolocator_android`/`geolocator_apple`'dan re-export edilir, ayrı bir
/// import gerekmez (geolocator 14.0.3'te doğrulandı).
final class GeolocatorBackgroundLocationAdapter
    implements BackgroundLocationPort {
  /// [GeolocatorBackgroundLocationAdapter] oluşturur.
  const GeolocatorBackgroundLocationAdapter();

  @override
  Future<BackgroundLocationPermissionStatus> checkPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const BackgroundLocationServiceDisabled();
    }
    return _toStatus(await Geolocator.checkPermission());
  }

  @override
  Future<BackgroundLocationPermissionStatus> requestPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const BackgroundLocationServiceDisabled();
    }
    return _toStatus(await Geolocator.requestPermission());
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Stream<LatLng> positionStream({
    BackgroundLocationConfig config = const BackgroundLocationConfig(),
  }) async* {
    final status = await checkPermission();
    final alwaysGranted = status is BackgroundLocationPermissionGranted;
    final settings = _toLocationSettings(config, alwaysGranted: alwaysGranted);
    yield* Geolocator.getPositionStream(
      locationSettings: settings,
    ).map(_toLatLng);
  }

  LocationSettings _toLocationSettings(
    BackgroundLocationConfig config, {
    required bool alwaysGranted,
  }) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: config.distanceFilter,
        // Yalnızca "her zaman" izni varken foreground service'i devreye
        // sok — whileInUse-only durumda bildirim göstermeye gerek yok,
        // zaten normal (uygulama açıkken) bir stream'den farkı olmaz.
        // ForegroundNotificationConfig'in setOngoing/enableWakeLock
        // varsayılanları (ikisi de false) BİLEREK korunuyor — bildirim
        // kapatılabilir kalır, WakeLock alınmaz; "sabit yüksek hız pil
        // katilidir" uyarısıyla tutarlı muhafazakar varsayılan (bkz. görev
        // raporu).
        foregroundNotificationConfig: alwaysGranted
            ? ForegroundNotificationConfig(
                notificationTitle: config.notificationTitle,
                notificationText: config.notificationText,
                notificationChannelName: config.notificationChannelName,
              )
            : null,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: config.distanceFilter,
        activityType: ActivityType.fitness,
        // true: pil optimizasyonu — hareket beklenmediğinde OS güncellemeleri
        // otomatik duraklatabilir.
        pauseLocationUpdatesAutomatically: true,
        // Yalnızca "her zaman" izni varken arka plan güncellemelerine izin
        // ver; whileInUse-only durumda iOS zaten arka planda konum
        // vermeyecek, bu bayrak sadece niyeti netleştiriyor.
        allowBackgroundLocationUpdates: alwaysGranted,
        showBackgroundLocationIndicator: alwaysGranted,
      );
    }
    // Diğer platformlar (test/CI, web, masaüstü): generic, foreground-only
    // ayarlar.
    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: config.distanceFilter,
    );
  }

  LatLng _toLatLng(Position position) {
    return LatLng(latitude: position.latitude, longitude: position.longitude);
  }

  BackgroundLocationPermissionStatus _toStatus(LocationPermission permission) {
    return switch (permission) {
      LocationPermission.always => const BackgroundLocationPermissionGranted(),
      LocationPermission.whileInUse =>
        const BackgroundLocationPermissionWhileInUseOnly(),
      LocationPermission.denied || LocationPermission.unableToDetermine =>
        const BackgroundLocationPermissionDenied(),
      LocationPermission.deniedForever =>
        const BackgroundLocationPermissionDeniedForever(),
    };
  }
}
