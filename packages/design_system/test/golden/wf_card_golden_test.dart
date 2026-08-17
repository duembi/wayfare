// bkz. wf_button_golden_test.dart'ın @Tags doc'u — aynı gerekçe.
@Tags(['golden'])
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('WfCard (light)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WfTheme.light(),
        home: const Scaffold(
          body: Center(
            child: WfCard(child: Text('Rota: Kadıköy sahil yürüyüşü')),
          ),
        ),
      ),
    );

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/wf_card_light.png'),
    );
  });
}
