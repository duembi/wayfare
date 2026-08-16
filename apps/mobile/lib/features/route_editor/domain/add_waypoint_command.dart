import 'package:core/core.dart';
import 'package:routes/features/route_editor/domain/editor_command.dart';
import 'package:routes/features/route_editor/domain/waypoint_editor.dart';

/// Haritaya dokunulduğunda bir waypoint eklenmesi. [index] genelde listenin
/// sonu (`waypoints.length`) ama mevcut bir bacağın üstüne dokunulduğunda
/// arayı ikiye bölmek için aranın ortasına eklemeyi de destekler.
final class AddWaypointCommand implements EditorCommand {
  /// [AddWaypointCommand] oluşturur.
  const AddWaypointCommand({required this.index, required this.waypoint});

  /// Eklenecek konum.
  final int index;

  /// Eklenecek waypoint.
  final Waypoint waypoint;

  @override
  void execute(WaypointEditor editor) => editor.insert(index, waypoint);

  @override
  void undo(WaypointEditor editor) => editor.removeAt(index);
}
