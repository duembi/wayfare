import 'package:core/domain/domain.dart';

/// Konum izni ve konum okuma için port (Sprint 1.2). `geolocator` gibi bir
/// SDK'nın somut implementasyonu `packages/adapters`'da yaşar.
abstract interface class LocationPort {
  /// Mevcut izin durumunu, kullanıcıya sormadan kontrol eder.
  Future<LocationPermissionStatus> checkPermission();

  /// İzin iste. OS'un kendi izin diyaloğunu tetikler.
  Future<LocationPermissionStatus> requestPermission();

  /// Uygulamanın OS ayarlar sayfasını açar (izin kalıcı reddedildiğinde).
  Future<bool> openAppSettings();

  /// Cihazın konum servisleri (GPS) ayarlarını açar — [LocationServiceDisabled]
  /// izin durumundan farklı bir sorun, uygulama izninden bağımsız.
  Future<bool> openLocationSettings();

  /// Tek seferlik güncel konum.
  Future<LatLng> getCurrentPosition();

  /// Sürekli konum güncellemeleri.
  Stream<LatLng> positionStream();
}
