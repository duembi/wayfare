import 'package:design_system/src/tokens/tokens.dart';
import 'package:flutter/material.dart';

/// Material'in `Card`'ını WF radius/elevation/spacing token'larıyla sarmalar.
final class WfCard extends StatelessWidget {
  /// [child]'ı WF varsayılan iç boşluğuyla ([WfSpacing.md]) bir karta sarar.
  const WfCard({required this.child, this.padding, super.key});

  /// Kart içeriği.
  final Widget child;

  /// İç boşluk; verilmezse [WfSpacing.md] kullanılır.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: WfElevation.low,
      shape: const RoundedRectangleBorder(borderRadius: WfRadius.lgBorder),
      child: Padding(
        padding: padding ?? const EdgeInsets.all(WfSpacing.md),
        child: child,
      ),
    );
  }
}
