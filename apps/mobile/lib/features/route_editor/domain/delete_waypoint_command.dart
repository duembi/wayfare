import 'package:core/core.dart';
import 'package:routes/features/route_editor/domain/editor_command.dart';
import 'package:routes/features/route_editor/domain/waypoint_editor.dart';

/// Bir waypoint'e uzun basılarak silinmesi. [waypoint] silme anında (execute
/// çağrılmadan ÖNCE) yakalanmalı — silindikten sonra editörden tekrar
/// okunamaz, undo bu değeri geri koymak için ona ihtiyaç duyar.
final class DeleteWaypointCommand implements EditorCommand {
  /// [DeleteWaypointCommand] oluşturur.
  const DeleteWaypointCommand({required this.index, required this.waypoint});

  /// Silinen waypoint'in listedeki konumu.
  final int index;

  /// Silinen waypoint — undo'da aynı konuma geri eklenir.
  final Waypoint waypoint;

  @override
  void execute(WaypointEditor editor) => editor.removeAt(index);

  @override
  void undo(WaypointEditor editor) => editor.insert(index, waypoint);
}
