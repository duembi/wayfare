// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:routes/main.dart';

void main() {
  testWidgets('Counter increments smoke test', (tester) async {
    // Test ortamının varsayılan locale'i tr olmayabilir —
    // localeResolutionCallback'i gerçekten sınamak için burada açıkça tr'ye
    // sabitliyoruz. WidgetsApp locale çözümlemesini
    // `platformDispatcher.locales` (çoğul) listesinden yapıyor, `.locale`
    // (tekil) değil — o yüzden `localesTestValue` gerekiyor.
    tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    // Türkçe (varsayılan) l10n metinleri gerçekten render ediliyor mu?
    expect(find.text('Wayfare'), findsOneWidget);
    expect(find.text('Butona bu kadar kez bastınız:'), findsOneWidget);

    // Verify that our counter starts at 0.
    expect(find.text('0'), findsOneWidget);
    expect(find.text('1'), findsNothing);

    // Tap the '+' icon and trigger a frame.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    // Verify that our counter has incremented.
    expect(find.text('0'), findsNothing);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets("Desteklenmeyen cihaz dili İngilizce'ye düşer", (
    tester,
  ) async {
    // fr desteklenen bir dil değil (sadece tr/en) — localeResolutionCallback
    // sessizce tr'ye değil, açıkça en'e düşmeli.
    tester.binding.platformDispatcher.localesTestValue = const [Locale('fr')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(
      find.text('You have pushed the button this many times:'),
      findsOneWidget,
    );
    expect(find.text('Butona bu kadar kez bastınız:'), findsNothing);
  });
}
