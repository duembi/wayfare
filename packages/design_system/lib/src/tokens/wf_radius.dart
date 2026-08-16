import 'package:flutter/widgets.dart' show BorderRadius, Radius;

/// Köşe yarıçapı skalası.
final class WfRadius {
  const WfRadius._();

  /// 4 — küçük öğeler (chip iç köşesi vb.).
  static const double sm = 4;

  /// 8 — standart buton/alan köşesi.
  static const double md = 8;

  /// 16 — kart, bottom sheet gibi büyük yüzeyler.
  static const double lg = 16;

  /// 999 — tam yuvarlak (pill) köşe.
  static const double full = 999;

  /// [sm] değerinin hazır `BorderRadius`ı.
  static const BorderRadius smBorder = BorderRadius.all(Radius.circular(sm));

  /// [md] değerinin hazır `BorderRadius`ı.
  static const BorderRadius mdBorder = BorderRadius.all(Radius.circular(md));

  /// [lg] değerinin hazır `BorderRadius`ı.
  static const BorderRadius lgBorder = BorderRadius.all(Radius.circular(lg));

  /// [full] değerinin hazır `BorderRadius`ı.
  static const BorderRadius fullBorder = BorderRadius.all(
    Radius.circular(full),
  );
}
