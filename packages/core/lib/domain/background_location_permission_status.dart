import 'package:core/domain/location_permission_status.dart';

/// Arka planda ("her zaman"/`always`) konum izninin durumu (Faz 3 — arka
/// plan konum altyapısı).
///
/// [LocationPermissionStatus]'tan (bkz. `location_permission_status.dart`)
/// KASITLI olarak ayrı bir hiyerarşi: `geolocator`'ın `LocationPermission`
/// enum'ında `whileInUse` ve `always` AYRI değerlerdir, ama mevcut
/// `LocationPermissionStatus._toStatus` bilerek ikisini de
/// `LocationPermissionGranted`'a indirger (uygulamanın geri kalanı için
/// "whileInUse yeter" — arka plan izni istemeye hiç gerek yok). Arka plan
/// takibi içinse bu ayrımı KORUMAMIZ gerekiyor: "always" verilmediyse
/// foreground-only fallback'e düşülmeli, bu da HATA değil, ayrı ve geçerli
/// bir durumdur (bkz. docs/01_MIMARI_VE_TEKNOLOJI.md "Store onayı uyarısı" —
/// "yalnızca kullanırken" ile çalışan bir fallback mod zorunlu).
sealed class BackgroundLocationPermissionStatus {
  const BackgroundLocationPermissionStatus();
}

/// "Her zaman" (always) izni verildi — Android'de foreground service +
/// kalıcı bildirim, iOS'ta `UIBackgroundModes: location` ile gerçek arka
/// plan takibi yapılabilir.
final class BackgroundLocationPermissionGranted
    extends BackgroundLocationPermissionStatus {
  /// [BackgroundLocationPermissionGranted] oluşturur.
  const BackgroundLocationPermissionGranted();
}

/// Yalnızca "uygulama kullanılırken" (whileInUse) izni var — "her zaman"
/// hiç istenmedi ya da reddedildi. HATA DEĞİLDİR: çağıran, aynı API'yi
/// (`BackgroundLocationPort.positionStream`) foreground-only fallback modda
/// kullanmaya devam edebilir.
final class BackgroundLocationPermissionWhileInUseOnly
    extends BackgroundLocationPermissionStatus {
  /// [BackgroundLocationPermissionWhileInUseOnly] oluşturur.
  const BackgroundLocationPermissionWhileInUseOnly();
}

/// Konum izni tamamen reddedildi (whileInUse dahil) — tekrar sorulabilir.
final class BackgroundLocationPermissionDenied
    extends BackgroundLocationPermissionStatus {
  /// [BackgroundLocationPermissionDenied] oluşturur.
  const BackgroundLocationPermissionDenied();
}

/// Konum izni kalıcı reddedildi — sadece OS ayarlarından değiştirilebilir.
final class BackgroundLocationPermissionDeniedForever
    extends BackgroundLocationPermissionStatus {
  /// [BackgroundLocationPermissionDeniedForever] oluşturur.
  const BackgroundLocationPermissionDeniedForever();
}

/// Cihazda konum servisi (GPS) tamamen kapalı — izinden bağımsız.
final class BackgroundLocationServiceDisabled
    extends BackgroundLocationPermissionStatus {
  /// [BackgroundLocationServiceDisabled] oluşturur.
  const BackgroundLocationServiceDisabled();
}
