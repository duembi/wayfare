import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/features/route_editor/domain/add_waypoint_command.dart';
import 'package:routes/features/route_editor/domain/command_stack.dart';
import 'package:routes/features/route_editor/domain/delete_waypoint_command.dart';

import 'fake_waypoint_editor.dart';

Waypoint _wp(String id) =>
    Waypoint(id: id, location: const LatLng(latitude: 0, longitude: 0));

void main() {
  test('execute uygular ve undo/redo ile geri alınıp yinelenebilir', () {
    final editor = FakeWaypointEditor();
    final stack = CommandStack()
      ..execute(AddWaypointCommand(index: 0, waypoint: _wp('a')), editor);
    expect(editor.waypoints.map((w) => w.id), ['a']);
    expect(stack.canUndo, isTrue);
    expect(stack.canRedo, isFalse);

    stack.undo(editor);
    expect(editor.waypoints, isEmpty);
    expect(stack.canUndo, isFalse);
    expect(stack.canRedo, isTrue);

    stack.redo(editor);
    expect(editor.waypoints.map((w) => w.id), ['a']);
    expect(stack.canRedo, isFalse);
  });

  test('boş yığında undo/redo sessizce hiçbir şey yapmaz', () {
    final editor = FakeWaypointEditor();
    CommandStack()
      ..undo(editor)
      ..redo(editor);
    expect(editor.waypoints, isEmpty);
  });

  test('yeni bir execute, redo yığınını temizler', () {
    final editor = FakeWaypointEditor();
    final stack = CommandStack()
      ..execute(AddWaypointCommand(index: 0, waypoint: _wp('a')), editor)
      ..execute(AddWaypointCommand(index: 1, waypoint: _wp('b')), editor)
      // 'b' geri alındı, redo yığınında.
      ..undo(editor);
    expect(stack.canRedo, isTrue);

    stack.execute(DeleteWaypointCommand(index: 0, waypoint: _wp('a')), editor);
    expect(
      stack.canRedo,
      isFalse,
      reason: "'b'yi geri getiren redo artık geçersiz",
    );
  });

  test('geçmiş son 50 komutla sınırlı kalır', () {
    final editor = FakeWaypointEditor();
    final stack = CommandStack();

    for (var i = 0; i < 60; i++) {
      stack.execute(AddWaypointCommand(index: i, waypoint: _wp('w$i')), editor);
    }
    expect(editor.waypoints, hasLength(60));

    // Yığında sadece son 50 komut var — 50 undo tüm geçmişi tüketmeli ve
    // editörde 60 - 50 = 10 waypoint kalmalı (ilk 10 komut asla geri
    // alınamaz, yığından zaten düşürüldü).
    for (var i = 0; i < 50; i++) {
      stack.undo(editor);
    }
    expect(stack.canUndo, isFalse);
    expect(editor.waypoints, hasLength(10));
  });
}
