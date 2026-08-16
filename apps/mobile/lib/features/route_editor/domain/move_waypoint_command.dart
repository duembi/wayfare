import 'package:core/core.dart';
import 'package:routes/features/route_editor/domain/editor_command.dart';
import 'package:routes/features/route_editor/domain/waypoint_editor.dart';

/// Bir waypoint'in sürüklenerek taşınması. Sürükleme sırasında ara
/// çerçeveler ayrı komut ÜRETMEMELİ (sadece geçici önizleme) — sunum
/// katmanı bu komutu yalnızca sürükleme BİTTİĞİNDE (parmak kalktığında),
/// başlangıç ve bitiş konumlarıyla bir kez oluşturmalı. Aksi halde undo
/// yığını tek bir sürüklemeden onlarca komutla dolar.
final class MoveWaypointCommand implements EditorCommand {
  /// [MoveWaypointCommand] oluşturur.
  const MoveWaypointCommand({
    required this.index,
    required this.from,
    required this.to,
  });

  /// Taşınan waypoint'in listedeki konumu. Salt bir taşıma sırasında liste
  /// uzunluğu değişmediğinden bu indeks execute/undo arasında geçerliliğini
  /// korur.
  final int index;

  /// Taşımadan önceki konum.
  final LatLng from;

  /// Taşımadan sonraki konum.
  final LatLng to;

  @override
  void execute(WaypointEditor editor) {
    final waypoint = editor.waypoints[index];
    editor.replaceAt(index, waypoint.copyWith(location: to));
  }

  @override
  void undo(WaypointEditor editor) {
    final waypoint = editor.waypoints[index];
    editor.replaceAt(index, waypoint.copyWith(location: from));
  }
}
