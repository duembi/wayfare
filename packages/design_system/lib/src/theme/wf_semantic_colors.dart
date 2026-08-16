import 'package:design_system/src/tokens/tokens.dart';
import 'package:flutter/material.dart';

/// Material'in `ColorScheme`'inde karşılığı olmayan ek semantik roller
/// (başarı/uyarı). `Theme.of(context).extension<WfSemanticColors>()!` ile
/// erişilir.
@immutable
final class WfSemanticColors extends ThemeExtension<WfSemanticColors> {
  /// Dört semantik rolü de açıkça vererek oluşturur.
  const WfSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.warning,
    required this.onWarning,
  });

  /// "Başarı" durumunu ifade eden zemin rengi.
  final Color success;

  /// [success] zemininin üzerindeki (kontrast) renk.
  final Color onSuccess;

  /// "Uyarı" durumunu ifade eden zemin rengi.
  final Color warning;

  /// [warning] zemininin üzerindeki (kontrast) renk.
  final Color onWarning;

  /// Açık tema için varsayılan semantik renkler.
  static const WfSemanticColors light = WfSemanticColors(
    success: wfSuccessLight,
    onSuccess: wfOnSuccessLight,
    warning: wfWarningLight,
    onWarning: wfOnWarningLight,
  );

  /// Koyu tema için varsayılan semantik renkler.
  static const WfSemanticColors dark = WfSemanticColors(
    success: wfSuccessDark,
    onSuccess: wfOnSuccessDark,
    warning: wfWarningDark,
    onWarning: wfOnWarningDark,
  );

  @override
  WfSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? warning,
    Color? onWarning,
  }) {
    return WfSemanticColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
    );
  }

  @override
  WfSemanticColors lerp(ThemeExtension<WfSemanticColors>? other, double t) {
    if (other is! WfSemanticColors) return this;
    return WfSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
    );
  }
}
