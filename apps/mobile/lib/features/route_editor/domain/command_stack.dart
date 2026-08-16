import 'package:routes/features/route_editor/domain/editor_command.dart';
import 'package:routes/features/route_editor/domain/waypoint_editor.dart';

/// Uygulanan komutların geçmişini tutar; undo/redo bu yığın üzerinden
/// yürür. Sınırsız büyümez — son [maxSize] komuttan eskisi düşürülür
/// (Sprint 1.3 kabul kriteri: "son 50").
final class CommandStack {
  /// [CommandStack] oluşturur.
  CommandStack({this.maxSize = 50});

  /// Tutulan maksimum komut sayısı.
  final int maxSize;

  final List<EditorCommand> _undoStack = [];
  final List<EditorCommand> _redoStack = [];

  /// Geri alınabilecek bir komut var mı.
  bool get canUndo => _undoStack.isNotEmpty;

  /// Yinelenebilecek bir komut var mı.
  bool get canRedo => _redoStack.isNotEmpty;

  /// [command]'ı [editor] üzerinde uygular ve geçmişe ekler. Redo yığınını
  /// temizler — yeni bir eylem, önceden geri alınmış eylemlerin "geleceğini"
  /// geçersiz kılar (standart undo/redo semantiği).
  void execute(EditorCommand command, WaypointEditor editor) {
    command.execute(editor);
    _undoStack.add(command);
    if (_undoStack.length > maxSize) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  /// Son komutu geri alır. Geçmiş boşsa hiçbir şey yapmaz.
  void undo(WaypointEditor editor) {
    if (_undoStack.isEmpty) return;
    final command = _undoStack.removeLast()..undo(editor);
    _redoStack.add(command);
  }

  /// Son geri alınan komutu yineler. Redo yığını boşsa hiçbir şey yapmaz.
  void redo(WaypointEditor editor) {
    if (_redoStack.isEmpty) return;
    final command = _redoStack.removeLast()..execute(editor);
    _undoStack.add(command);
  }
}
