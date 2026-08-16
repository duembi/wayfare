import 'package:design_system/src/tokens/tokens.dart';
import 'package:flutter/material.dart';

/// `showModalBottomSheet`'i WF radius/spacing token'larıyla sarmalar —
/// uygulama kodu doğrudan `showModalBottomSheet` çağırmaz.
final class WfBottomSheet {
  const WfBottomSheet._();

  /// WF şekli/iç boşluğuyla bir modal bottom sheet açar.
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(WfRadius.lg)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(WfSpacing.md),
        child: builder(context),
      ),
    );
  }
}
