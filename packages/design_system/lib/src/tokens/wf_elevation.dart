/// Yükseklik (gölge derinliği) skalası.
final class WfElevation {
  const WfElevation._();

  /// 0 — gölgesiz, düz yüzey.
  static const double none = 0;

  /// 1 — hafif kabartma (buton, kart varsayılanı).
  static const double low = 1;

  /// 3 — orta kabartma.
  static const double medium = 3;

  /// 6 — belirgin kabartma (menü, bottom sheet).
  static const double high = 6;

  /// 12 — en üst katman (dialog, modal).
  static const double highest = 12;
}
