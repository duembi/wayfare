/// Konum izni durumu. Sunum katmanı buna göre rationale/izin-iste/ayarlara-
/// yönlendir akışını seçer (Sprint 1.2).
sealed class LocationPermissionStatus {
  const LocationPermissionStatus();
}

/// İzin verildi (kullanımdayken veya her zaman).
final class LocationPermissionGranted extends LocationPermissionStatus {
  /// [LocationPermissionGranted] oluşturur.
  const LocationPermissionGranted();
}

/// İzin reddedildi ama tekrar sorulabilir.
final class LocationPermissionDenied extends LocationPermissionStatus {
  /// [LocationPermissionDenied] oluşturur.
  const LocationPermissionDenied();
}

/// İzin kalıcı olarak reddedildi — sadece OS ayarlarından değiştirilebilir.
final class LocationPermissionDeniedForever extends LocationPermissionStatus {
  /// [LocationPermissionDeniedForever] oluşturur.
  const LocationPermissionDeniedForever();
}

/// Cihazda konum servisi (GPS) tamamen kapalı — izinden bağımsız bir durum.
final class LocationServiceDisabled extends LocationPermissionStatus {
  /// [LocationServiceDisabled] oluşturur.
  const LocationServiceDisabled();
}
