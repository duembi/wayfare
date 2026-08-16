import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/features/route_editor/domain/add_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/delete_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/move_waypoint_command.dart';

import 'fake_waypoint_editor.dart';

const _a = Waypoint(id: 'a', location: LatLng(latitude: 1, longitude: 1));
const _b = Waypoint(id: 'b', location: LatLng(latitude: 2, longitude: 2));

void main() {
  group('AddWaypointCommand', () {
    test('execute listenin sonuna ekler, undo kaldırır', () {
      final editor = FakeWaypointEditor([_a]);
      final command = const AddWaypointCommand(
        index: 1,
        waypoint: _b,
      )..execute(editor);
      expect(editor.waypoints, [_a, _b]);

      command.undo(editor);
      expect(editor.waypoints, [_a]);
    });

    test('execute aranın ortasına ekleyebilir', () {
      final editor = FakeWaypointEditor([_a, _b]);
      const middle = Waypoint(
        id: 'm',
        location: LatLng(latitude: 1.5, longitude: 1.5),
      );
      final command = const AddWaypointCommand(
        index: 1,
        waypoint: middle,
      )..execute(editor);
      expect(editor.waypoints, [_a, middle, _b]);

      command.undo(editor);
      expect(editor.waypoints, [_a, _b]);
    });
  });

  group('MoveWaypointCommand', () {
    test('execute konumu değiştirir, undo eski konuma döner', () {
      final editor = FakeWaypointEditor([_a]);
      const newLocation = LatLng(latitude: 9, longitude: 9);
      final command = MoveWaypointCommand(
        index: 0,
        from: _a.location,
        to: newLocation,
      )..execute(editor);
      expect(editor.waypoints.single.location, newLocation);
      // id sabit kalır — taşıma kimliği değiştirmez.
      expect(editor.waypoints.single.id, _a.id);

      command.undo(editor);
      expect(editor.waypoints.single.location, _a.location);
    });
  });

  group('DeleteWaypointCommand', () {
    test('execute kaldırır, undo aynı konuma geri ekler', () {
      final editor = FakeWaypointEditor([_a, _b]);
      final command = const DeleteWaypointCommand(
        index: 0,
        waypoint: _a,
      )..execute(editor);
      expect(editor.waypoints, [_b]);

      command.undo(editor);
      expect(editor.waypoints, [_a, _b]);
    });
  });
}
