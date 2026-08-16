import 'package:design_system/src/tokens/tokens.dart';
import 'package:flutter/material.dart';

/// Material'in `Chip`'ini WF radius token'ıyla sarmalar.
final class WfChip extends StatelessWidget {
  /// [label] etiketli bir chip oluşturur.
  const WfChip({required this.label, this.onDeleted, this.avatar, super.key});

  /// Chip metni.
  final String label;

  /// Verilirse chip'e bir silme (x) ikonu eklenir.
  final VoidCallback? onDeleted;

  /// Etiketten önce gösterilecek isteğe bağlı avatar/ikon.
  final Widget? avatar;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      avatar: avatar,
      onDeleted: onDeleted,
      shape: const RoundedRectangleBorder(borderRadius: WfRadius.fullBorder),
    );
  }
}
