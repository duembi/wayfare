import 'package:design_system/src/tokens/tokens.dart';
import 'package:flutter/material.dart';

/// Material'in `Chip`'ini WF radius token'ıyla sarmalar.
///
/// [onSelected] verilirse (Sprint 2.1 filtre çip'leri için) `FilterChip`
/// olarak, verilmezse önceki davranışıyla düz `Chip` olarak render edilir —
/// var olan (silinebilir, seçilemez) kullanım yerleri etkilenmesin diye.
final class WfChip extends StatelessWidget {
  /// [label] etiketli bir chip oluşturur.
  const WfChip({
    required this.label,
    this.onDeleted,
    this.avatar,
    this.selected = false,
    this.onSelected,
    super.key,
  });

  /// Chip metni.
  final String label;

  /// Verilirse chip'e bir silme (x) ikonu eklenir.
  final VoidCallback? onDeleted;

  /// Etiketten önce gösterilecek isteğe bağlı avatar/ikon.
  final Widget? avatar;

  /// Seçili mi — sadece [onSelected] verildiğinde anlamlı.
  final bool selected;

  /// Verilirse chip seçilebilir bir filtre çip'i olur (`FilterChip`).
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    const shape = RoundedRectangleBorder(borderRadius: WfRadius.fullBorder);
    if (onSelected != null) {
      return FilterChip(
        label: Text(label),
        avatar: avatar,
        selected: selected,
        onSelected: onSelected,
        shape: shape,
      );
    }
    return Chip(
      label: Text(label),
      avatar: avatar,
      onDeleted: onDeleted,
      shape: shape,
    );
  }
}
