import 'package:core/domain/domain.dart';

/// Harita kamerası kontrolü için port — sunum katmanı MapLibre SDK'sını
/// doğrudan kullanmaz, bunun arkasından geçer (Sprint 1.2).
abstract interface class MapPort {
  /// Kamerayı verilen konuma taşır (animasyonlu).
  Future<void> moveCamera(CameraPosition position);

  /// Son bilinen kamera durumu; harita henüz oluşturulmadıysa `null`.
  CameraPosition? get lastKnownCamera;
}
