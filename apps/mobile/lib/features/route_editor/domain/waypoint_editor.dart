import 'package:core/core.dart';

/// Komutların (bkz. EditorCommand) üzerinde çalıştığı, waypoint listesini
/// mutasyona uğratan alıcı (Command deseninin "receiver"ı). Gerçek
/// implementasyonu (Riverpod `Notifier`) sunum/uygulama katmanında yaşar —
/// bu arayüz komutları o katmana bağımlı kılmadan test edilebilir tutar.
abstract interface class WaypointEditor {
  /// Güncel waypoint listesi, sırayla.
  List<Waypoint> get waypoints;

  /// [index] konumuna [waypoint] ekler.
  void insert(int index, Waypoint waypoint);

  /// [index] konumundaki waypoint'i kaldırır.
  void removeAt(int index);

  /// [index] konumundaki waypoint'i [waypoint] ile değiştirir.
  void replaceAt(int index, Waypoint waypoint);
}
