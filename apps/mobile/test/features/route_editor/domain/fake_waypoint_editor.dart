import 'package:core/core.dart';
import 'package:routes/features/route_editor/domain/waypoint_editor.dart';

/// Testlerde kullanılan, bellek içi bir liste üzerinde çalışan basit
/// [WaypointEditor] implementasyonu — Riverpod'a bağımlı olmadan komutların
/// saf mantığını test etmeyi sağlar.
final class FakeWaypointEditor implements WaypointEditor {
  FakeWaypointEditor([List<Waypoint> initial = const []])
    : _waypoints = List.of(initial);

  final List<Waypoint> _waypoints;

  @override
  List<Waypoint> get waypoints => List.unmodifiable(_waypoints);

  @override
  void insert(int index, Waypoint waypoint) =>
      _waypoints.insert(index, waypoint);

  @override
  void removeAt(int index) => _waypoints.removeAt(index);

  @override
  void replaceAt(int index, Waypoint waypoint) => _waypoints[index] = waypoint;
}
