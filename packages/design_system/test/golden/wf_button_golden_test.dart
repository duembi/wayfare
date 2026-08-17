// `golden` etiketi: CI bu testleri ATLAR (bkz. .github/workflows/ci.yml) —
// bu goldenler macOS'te üretildi (bkz. Ç5 commit'i), Linux CI runner'ında
// font/anti-aliasing farkları yüzünden piksel piksel eşleşmiyor (gerçek bir
// CI çalışmasıyla doğrulandı — kod değil, platform farkı). Sadece yerel
// `melos test`'te çalışır.
@Tags(['golden'])
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('WfButton — primary/secondary/text (light)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WfTheme.light(),
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                WfButton.primary(label: 'Primary', onPressed: () {}),
                const SizedBox(height: WfSpacing.sm),
                WfButton.secondary(label: 'Secondary', onPressed: () {}),
                const SizedBox(height: WfSpacing.sm),
                WfButton.text(label: 'Text', onPressed: () {}),
              ],
            ),
          ),
        ),
      ),
    );

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/wf_button_light.png'),
    );
  });
}
