/// Mesafeyi kullanıcıya gösterilecek metne çevirir (`123 m` / `1.2 km`).
///
/// `route_editor_screen.dart`'ın `_formatDistance`'ıyla aynı mantık —
/// keşif kartlarının da aynı metrikleri göstermesi gerektiği için (Sprint
/// 2.1) buraya, paylaşılabilir bir yere taşındı. `route_editor_screen.dart`
/// BİLEREK değiştirilmedi — çalışan, test edilmiş kodu riske atmadan sadece
/// yeni ekran bu paylaşılan yardımcıyı kullanıyor.
String formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}

/// Süreyi kullanıcıya gösterilecek metne çevirir (`45 dk` / `1sa 20dk`).
///
/// bkz. [formatDistance]'ın taşınma gerekçesi.
String formatDuration(double seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '$minutes dk';
  final hours = minutes ~/ 60;
  final remainingMinutes = minutes % 60;
  return '${hours}sa ${remainingMinutes}dk';
}
