import 'package:core/core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as maplibre;

/// [MapPort]'un MapLibre implementasyonu. `maplibre_gl`'in kendi
/// `CameraPosition`/`LatLng` tipleri core'un domain tipleriyle isim
/// çakıştığı için burada `maplibre.` önekiyle kullanılıyor.
///
/// Bir `MapLibreMapController`, harita widget'ının `onMapCreated`
/// callback'i çağrılana kadar mevcut olmaz — bu yüzden bu adapter widget
/// katmanında, controller elde edildikten sonra oluşturulur.
final class MapLibreAdapter implements MapPort {
  /// Verilen controller üzerinden çalışan bir adapter oluşturur.
  const MapLibreAdapter(this._controller);

  final maplibre.MapLibreMapController _controller;

  @override
  Future<void> moveCamera(CameraPosition position) async {
    await _controller.animateCamera(
      maplibre.CameraUpdate.newCameraPosition(_toMapLibre(position)),
    );
  }

  @override
  CameraPosition? get lastKnownCamera {
    final camera = _controller.cameraPosition;
    if (camera == null) return null;
    return _toDomain(camera);
  }

  @override
  Future<void> setBearing(double degrees) async {
    // `moveCamera` (animasyonsuz) kasıtlı — bkz. [MapPort.setBearing] doc'u.
    // `CameraUpdate.bearingTo` SADECE bearing'i değiştirir, hedef/zoom/tilt
    // olduğu gibi kalır.
    await _controller.moveCamera(maplibre.CameraUpdate.bearingTo(degrees));
  }

  maplibre.CameraPosition _toMapLibre(CameraPosition position) {
    return maplibre.CameraPosition(
      target: maplibre.LatLng(
        position.target.latitude,
        position.target.longitude,
      ),
      zoom: position.zoom,
      bearing: position.bearing,
      tilt: position.tilt,
    );
  }

  CameraPosition _toDomain(maplibre.CameraPosition camera) {
    return CameraPosition(
      target: LatLng(
        latitude: camera.target.latitude,
        longitude: camera.target.longitude,
      ),
      zoom: camera.zoom,
      bearing: camera.bearing,
      tilt: camera.tilt,
    );
  }
}
