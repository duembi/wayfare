import 'package:design_system/src/tokens/tokens.dart';
import 'package:flutter/material.dart';

enum _WfButtonVariant { primary, secondary, text }

/// Material'in üç buton türünü (Elevated/Outlined/Text) tek WF API'si
/// arkasında sarmalar — uygulama kodu doğrudan Material buton widget'larına
/// erişmez.
final class WfButton extends StatelessWidget {
  /// Birincil eylem butonu (dolu, `ElevatedButton` üzerine kurulu).
  const WfButton.primary({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  }) : _variant = _WfButtonVariant.primary;

  /// İkincil eylem butonu (çerçeveli, `OutlinedButton` üzerine kurulu).
  const WfButton.secondary({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  }) : _variant = _WfButtonVariant.secondary;

  /// En düşük vurgulu buton (`TextButton` üzerine kurulu).
  const WfButton.text({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  }) : _variant = _WfButtonVariant.text;

  /// Buton metni.
  final String label;

  /// Basıldığında çalışır; `null` verilirse buton devre dışı görünür.
  final VoidCallback? onPressed;

  /// Metinden önce gösterilecek isteğe bağlı ikon.
  final IconData? icon;

  final _WfButtonVariant _variant;

  @override
  Widget build(BuildContext context) {
    final content = icon == null
        ? Text(label)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: WfSpacing.xs),
              Text(label),
            ],
          );

    const shape = RoundedRectangleBorder(borderRadius: WfRadius.mdBorder);

    return switch (_variant) {
      _WfButtonVariant.primary => ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          elevation: WfElevation.low,
          shape: shape,
        ),
        child: content,
      ),
      _WfButtonVariant.secondary => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(shape: shape),
        child: content,
      ),
      _WfButtonVariant.text => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(shape: shape),
        child: content,
      ),
    };
  }
}
