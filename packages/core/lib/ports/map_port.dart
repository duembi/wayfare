import 'package:core/domain/domain.dart';

/// Harita kamerası kontrolü için port — sunum katmanı MapLibre SDK'sını
/// doğrudan kullanmaz, bunun arkasından geçer (Sprint 1.2).
abstract interface class MapPort {
  /// Kamerayı verilen konuma taşır (animasyonlu).
  Future<void> moveCamera(CameraPosition position);

  /// Son bilinen kamera durumu; harita henüz oluşturulmadıysa `null`.
  CameraPosition? get lastKnownCamera;

  /// Kamera dönüşünü (bearing) [degrees]'e ayarlar; hedef/zoom/tilt'e
  /// DOKUNMAZ (Faz 3, pusula-takipli harita döndürme). [moveCamera]'nın
  /// aksine ANİMASYONSUZ ve ANINDA uygulanır — pusula okumaları saniyede
  /// birkaç kez gelebiliyor (bkz. `HeadingSmoother`), her okumada ayrı bir
  /// kamera animasyonu başlatmak animasyonların üst üste binmesine/titreşime
  /// yol açar.
  Future<void> setBearing(double degrees);
}
