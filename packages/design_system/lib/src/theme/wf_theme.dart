import 'package:design_system/src/theme/wf_semantic_colors.dart';
import 'package:design_system/src/tokens/tokens.dart';
import 'package:flutter/material.dart';

/// Açık/koyu tema üretimi tek noktadan buradan geçer. Uygulama kodu asla
/// `ThemeData`'yı elle kurmaz — [WfTheme.light] / [WfTheme.dark] kullanır.
final class WfTheme {
  const WfTheme._();

  /// Açık temayı üretir.
  static ThemeData light() => _build(Brightness.light, WfSemanticColors.light);

  /// Koyu temayı üretir.
  static ThemeData dark() => _build(Brightness.dark, WfSemanticColors.dark);

  static ThemeData _build(
    Brightness brightness,
    WfSemanticColors semanticColors,
  ) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: wfSeedColor,
      brightness: brightness,
    );

    const textTheme = TextTheme(
      displayLarge: WfTypography.displayLarge,
      displayMedium: WfTypography.displayMedium,
      displaySmall: WfTypography.displaySmall,
      headlineLarge: WfTypography.headlineLarge,
      headlineMedium: WfTypography.headlineMedium,
      headlineSmall: WfTypography.headlineSmall,
      titleLarge: WfTypography.titleLarge,
      titleMedium: WfTypography.titleMedium,
      titleSmall: WfTypography.titleSmall,
      bodyLarge: WfTypography.bodyLarge,
      bodyMedium: WfTypography.bodyMedium,
      bodySmall: WfTypography.bodySmall,
      labelLarge: WfTypography.labelLarge,
      labelMedium: WfTypography.labelMedium,
      labelSmall: WfTypography.labelSmall,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme.apply(
        bodyColor: colorScheme.onSurface,
        displayColor: colorScheme.onSurface,
      ),
      extensions: [semanticColors],
    );
  }
}
