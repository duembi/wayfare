import 'package:flutter/widgets.dart' show Color;

/// Marka tohum rengi — tema katmanı buradan `ColorScheme.fromSeed` ile
/// açık/koyu paletleri türetir. Ürün adı/logo netleşene kadar placeholder;
/// karar verilince tek satır güncellenir.
const Color wfSeedColor = Color(0xFF3652AD);

/// Açık temada "başarı" semantik rengi.
const Color wfSuccessLight = Color(0xFF2E7D46);

/// Açık temada başarı renginin üzerindeki (kontrast) renk.
const Color wfOnSuccessLight = Color(0xFFFFFFFF);

/// Açık temada "uyarı" semantik rengi.
const Color wfWarningLight = Color(0xFF9A6700);

/// Açık temada uyarı renginin üzerindeki (kontrast) renk.
const Color wfOnWarningLight = Color(0xFFFFFFFF);

/// Koyu temada "başarı" semantik rengi.
const Color wfSuccessDark = Color(0xFF81C995);

/// Koyu temada başarı renginin üzerindeki (kontrast) renk.
const Color wfOnSuccessDark = Color(0xFF00390E);

/// Koyu temada "uyarı" semantik rengi.
const Color wfWarningDark = Color(0xFFFFCC80);

/// Koyu temada uyarı renginin üzerindeki (kontrast) renk.
const Color wfOnWarningDark = Color(0xFF4A2E00);
