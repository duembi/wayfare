import 'package:flutter/widgets.dart' show FontWeight, TextStyle;

/// Material 3 tip skalasıyla aynı 15 rol, aynı boyut/ağırlık/satır yüksekliği
/// varsayılanları. Marka fontu netleşene kadar `fontFamily` sistem fontuna
/// düşer (null) — karar verilince tek noktadan eklenir.
///
/// Bir `TextTheme`'e (Material tipi) dönüştürme işi bilerek burada değil,
/// tema katmanında yapılır — token katmanı Material'i bilmez.
final class WfTypography {
  const WfTypography._();

  /// En büyük ekran başlığı (57/64).
  static const TextStyle displayLarge = TextStyle(
    fontSize: 57,
    height: 64 / 57,
    fontWeight: FontWeight.w400,
  );

  /// Orta boy ekran başlığı (45/52).
  static const TextStyle displayMedium = TextStyle(
    fontSize: 45,
    height: 52 / 45,
    fontWeight: FontWeight.w400,
  );

  /// Küçük ekran başlığı (36/44).
  static const TextStyle displaySmall = TextStyle(
    fontSize: 36,
    height: 44 / 36,
    fontWeight: FontWeight.w400,
  );

  /// Büyük bölüm başlığı (32/40).
  static const TextStyle headlineLarge = TextStyle(
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w400,
  );

  /// Orta bölüm başlığı (28/36).
  static const TextStyle headlineMedium = TextStyle(
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w400,
  );

  /// Küçük bölüm başlığı (24/32).
  static const TextStyle headlineSmall = TextStyle(
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w400,
  );

  /// Büyük başlık — kart/dialog başlığı gibi (22/28).
  static const TextStyle titleLarge = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w500,
  );

  /// Orta başlık — liste öğesi başlığı gibi (16/24).
  static const TextStyle titleMedium = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w500,
  );

  /// Küçük başlık (14/20).
  static const TextStyle titleSmall = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
  );

  /// Büyük gövde metni — ana okuma metni (16/24).
  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
  );

  /// Orta gövde metni (14/20).
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
  );

  /// Küçük gövde metni — ikincil bilgi (12/16).
  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w400,
  );

  /// Büyük etiket — buton metni gibi (14/20).
  static const TextStyle labelLarge = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
  );

  /// Orta etiket — chip metni gibi (12/16).
  static const TextStyle labelMedium = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
  );

  /// En küçük etiket (11/16).
  static const TextStyle labelSmall = TextStyle(
    fontSize: 11,
    height: 16 / 11,
    fontWeight: FontWeight.w500,
  );
}
