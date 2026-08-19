import 'package:core/domain/lat_lng.dart';
import 'package:meta/meta.dart';

/// Aktif bir navigasyon oturumu sırasında GERÇEKTEN kaydedilen tek bir GPS
/// örneği (Faz 3 — "Rota tamamlama + iz kaydı + map matching").
///
/// `Waypoint`'ten (bkz. `waypoint.dart`) KASITLI olarak AYRI bir tip:
/// `Waypoint` kullanıcının rota editöründe ÖNCEDEN planladığı, elle
/// yerleştirdiği bir noktadır ve zaman bilgisi taşımaz; [TrackPoint] ise
/// `NavigationController`'ın konum akışından GERÇEK ZAMANLI biriktirdiği
/// bir izin (track) bir noktasıdır, [timestamp] bu yüzden zorunlu. Bu
/// ayrım `writeGpx` (planlanmış rota, `<rte>`) ile `writeGpxTrack`
/// (kaydedilmiş iz, `<trk>`) arasındaki aynı tasarım kararının domain
/// katmanındaki karşılığı — bkz. `gpx.dart`'taki `writeGpx` doc'u.
@immutable
final class TrackPoint {
  /// [TrackPoint] oluşturur.
  const TrackPoint({required this.location, required this.timestamp});

  /// Kaydedilen konum.
  final LatLng location;

  /// Bu konum örneğinin alındığı an.
  final DateTime timestamp;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TrackPoint &&
        other.location == location &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode => Object.hash(location, timestamp);

  @override
  String toString() => 'TrackPoint($location, $timestamp)';
}
