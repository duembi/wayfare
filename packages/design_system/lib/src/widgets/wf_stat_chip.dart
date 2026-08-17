import 'package:flutter/material.dart';

/// Etiket + değer çifti gösteren küçük bir sütun (ör. "Mesafe" / "3.2 km").
/// `route_editor_screen.dart`'ın özel `_StatChip`'iyle aynı görünüm —
/// keşif kartlarının da aynı metrikleri göstermesi için (Sprint 2.1)
/// paylaşılabilir hale getirildi.
final class WfStatChip extends StatelessWidget {
  /// [label]/[value] çifti gösteren bir stat gösterir.
  const WfStatChip({required this.label, required this.value, super.key});

  /// Küçük üst etiket (ör. "Mesafe").
  final String label;

  /// Ana değer (ör. "3.2 km").
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(value, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}
