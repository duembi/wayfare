// bkz. wf_button_golden_test.dart'ın @Tags doc'u — aynı gerekçe.
@Tags(['golden'])
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('WfChip (light)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WfTheme.light(),
        home: Scaffold(
          body: Center(
            child: WfChip(label: 'Yürüyüş', onDeleted: () {}),
          ),
        ),
      ),
    );

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/wf_chip_light.png'),
    );
  });
}
