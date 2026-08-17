// bkz. wf_button_golden_test.dart'ın @Tags doc'u — aynı gerekçe.
@Tags(['golden'])
library;

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('WfBottomSheet (light)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WfTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: WfButton.primary(
                label: 'Aç',
                onPressed: () {
                  unawaited(
                    WfBottomSheet.show<void>(
                      context: context,
                      builder: (context) =>
                          const Text('Rota seçenekleri', softWrap: false),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(WfButton));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(BottomSheet),
      matchesGoldenFile('goldens/wf_bottom_sheet_light.png'),
    );
  });
}
