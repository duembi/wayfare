import 'package:core/domain/domain.dart';

import 'package:core/ports/location_port.dart';

/// Arka plan (background) konum takibi için port (Faz 3 — "Arka plan konum
/// + foreground service + pil optimizasyonu").
///
/// [LocationPort]'tan (bkz. `location_port.dart`) KASITLI olarak AYRI bir
/// port — Interface Segregation gereği: uygulamanın büyük kısmı (rota
/// keşfi, harita üzerinde tek seferlik konum vb.) arka plan takibine hiç
/// ihtiyaç duymuyor ve bunu bilmemeli. Arka plan takibi ayrıca kendi
/// nedensellik zincirine sahip: ayrı bir OS izni ("her zaman"/`always`,
/// [BackgroundLocationPermissionStatus] ile modellenir), Android'de bir
/// foreground service + kalıcı bildirim, iOS'ta `UIBackgroundModes`. Bunu
/// `LocationPort`'a eklemek, onu tüketen HER controller'ı (ki çoğu arka
/// plana hiç dokunmuyor) bu native karmaşıklığa bağımlı kılardı.
///
/// ÖNEMLİ (görev kapsamı): bu port'un somut implementasyonu
/// (`GeolocatorBackgroundLocationAdapter`, `packages/adapters`) hiçbir
/// Riverpod provider'a bağlanmadı ve hiçbir ekran/controller tarafından
/// tüketilmiyor — sadece altyapı. Bkz. görev raporu "Status updates for
/// coordinator" bölümü.
abstract interface class BackgroundLocationPort {
  /// Mevcut "her zaman" (always) izin durumunu, kullanıcıya sormadan
  /// kontrol eder. `whileInUse` ile `always`'i ayırt eder — bu,
  /// `LocationPort.checkPermission`'ın döndürdüğü [LocationPermissionStatus]
  /// ile KARIŞTIRILMAMALI (o, ikisini de "granted" sayar).
  Future<BackgroundLocationPermissionStatus> checkPermission();

  /// "Her zaman" iznini iste. OS'un kendi izin diyaloğunu tetikler.
  ///
  /// Android 11+ / iOS: whileInUse zaten verilmişse bu ikinci çağrı OS'un
  /// "Her zaman izin ver" diyaloğunu tetikler (iki adımlı akış, OS
  /// tarafından dayatılır — geolocator bunu tek bir `requestPermission()`
  /// çağrısı arkasında soyutlar). whileInUse HİÇ verilmemişse önce onu,
  /// sonra "always"i ister.
  Future<BackgroundLocationPermissionStatus> requestPermission();

  /// Uygulamanın OS ayarlar sayfasını açar (izin kalıcı reddedildiğinde).
  Future<bool> openAppSettings();

  /// Cihazın konum servisi (GPS) ayarlarını açar.
  Future<bool> openLocationSettings();

  /// Sürekli konum güncellemeleri — ARKA PLANDA çalışabilecek şekilde.
  ///
  /// Davranış, mevcut izin durumuna göre KENDİLİĞİNDEN belirlenir, çağıranın
  /// önce izni kontrol etmesi GEREKMEZ:
  /// - "Her zaman" izni verilmişse: Android'de bir foreground service +
  ///   [config]'teki bilgilerle kalıcı bir bildirim başlatılır; iOS'ta
  ///   arka planda güncellemeler `UIBackgroundModes: location` sayesinde
  ///   devam eder.
  /// - Verilmemişse (yalnızca whileInUse, reddedildi, ya da hiç
  ///   sorulmadıysa): ASLA hata fırlatmaz/stream'i kapatmaz — sessizce
  ///   foreground-only bir moda düşer (uygulama ön plandayken normal konum
  ///   akışı, `LocationPort.positionStream()` ile aynı davranış). Bu fallback
  ///   zorunludur (bkz. docs/01_MIMARI_VE_TEKNOLOJI.md "Store onayı
  ///   uyarısı").
  Stream<LatLng> positionStream({
    BackgroundLocationConfig config = const BackgroundLocationConfig(),
  });
}
