import 'package:routes/features/route_editor/domain/waypoint_editor.dart';

/// Rota editöründeki tek bir kullanıcı eylemi (Command deseni, Sprint 1.3).
/// Kullanıcı harita üstünde hata yapacak — her eylem geri alınabilir olmalı,
/// bu yüzden `execute`/`undo` çifti zorunlu (tek yönlü bir "yap" metodu
/// yeterli değil).
abstract interface class EditorCommand {
  /// Eylemi [editor] üzerinde uygular.
  void execute(WaypointEditor editor);

  /// Eylemi [editor] üzerinde geri alır. `execute` sonrası hemen
  /// çağrıldığında editörü çağrı öncesi duruma getirmelidir.
  void undo(WaypointEditor editor);
}
