import 'package:core/core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Harita kamerasının son durumunu `shared_preferences`'ta saklar —
/// uygulama açılışları arasında hatırlanması gerekiyor (Sprint 1.2 kabul
/// kriteri), ama hassas bir veri olmadığı için (auth token'ların aksine)
/// flutter_secure_storage'a gerek yok.
final class CameraPositionRepository {
  /// [CameraPositionRepository] oluşturur.
  const CameraPositionRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _latKey = 'map_camera_lat';
  static const _lngKey = 'map_camera_lng';
  static const _zoomKey = 'map_camera_zoom';
  static const _bearingKey = 'map_camera_bearing';

  /// Kaydedilmiş bir kamera durumu varsa döner, yoksa `null`.
  CameraPosition? load() {
    final lat = _prefs.getDouble(_latKey);
    final lng = _prefs.getDouble(_lngKey);
    if (lat == null || lng == null) return null;

    return CameraPosition(
      target: LatLng(latitude: lat, longitude: lng),
      zoom: _prefs.getDouble(_zoomKey) ?? 14,
      bearing: _prefs.getDouble(_bearingKey) ?? 0,
    );
  }

  /// Kamera durumunu kaydeder.
  Future<void> save(CameraPosition position) async {
    await _prefs.setDouble(_latKey, position.target.latitude);
    await _prefs.setDouble(_lngKey, position.target.longitude);
    await _prefs.setDouble(_zoomKey, position.zoom);
    await _prefs.setDouble(_bearingKey, position.bearing);
  }
}
