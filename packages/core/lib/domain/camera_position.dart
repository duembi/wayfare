import 'package:core/domain/lat_lng.dart';

/// Harita kamerasının durumu — MapLibre'nin kendi `CameraPosition`'ını
/// domain katmanına sızdırmamak için var. Uygulama açılışları arasında
/// hatırlanır (Sprint 1.2 kabul kriteri).
final class CameraPosition {
  /// [CameraPosition] oluşturur.
  const CameraPosition({
    required this.target,
    this.zoom = 14,
    this.bearing = 0,
    this.tilt = 0,
  });

  /// Kamera merkezi.
  final LatLng target;

  /// Yakınlaştırma seviyesi.
  final double zoom;

  /// Kuzeye göre dönüş açısı, derece.
  final double bearing;

  /// Eğim açısı, derece.
  final double tilt;
}
