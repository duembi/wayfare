import 'package:core/domain/lat_lng.dart';
import 'package:meta/meta.dart';

/// Rota editöründe kullanıcının haritaya eklediği bir durak noktası.
///
/// [id] kararlı bir kimlik taşır (liste indeksi DEĞİL) — Command pattern
/// (undo/redo, Sprint 1.3) bir komutu geri alırken/tekrar uygularken
/// waypoint'i listedeki konumuyla değil bu kimlikle bulur; araya başka bir
/// waypoint eklenmiş/silinmiş olsa bile referans bozulmaz.
@immutable
final class Waypoint {
  /// [Waypoint] oluşturur.
  const Waypoint({required this.id, required this.location});

  /// Kararlı, uygulama içi benzersiz kimlik (ör. `uuid`).
  final String id;

  /// Coğrafi konum.
  final LatLng location;

  /// Aynı [id] ile, konumu değiştirilmiş bir kopya döner (sürükleme).
  Waypoint copyWith({LatLng? location}) {
    return Waypoint(id: id, location: location ?? this.location);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Waypoint && other.id == id && other.location == location;
  }

  @override
  int get hashCode => Object.hash(id, location);

  @override
  String toString() => 'Waypoint($id, $location)';
}
