// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/main.dart';

const _fakeUser = AuthUser(id: 'test-user', email: 'test@example.com');

/// Sabit, zaten oturum açmış bir kullanıcı döndüren sahte port. HomeScreen
/// artık go_router'ın redirect guard'ının arkasında (bkz. app/router.dart)
/// — bu testler gerçek Supabase'e bağlanmadan oraya ulaşabilmek için bunu
/// kullanır.
final class _FakeSignedInAuthPort implements AuthPort {
  @override
  Stream<AuthUser?> authStateChanges() =>
      Stream.value(_fakeUser).asBroadcastStream();

  @override
  AuthUser? get currentUser => _fakeUser;

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithEmail({
    required String email,
    required String password,
  }) async => const Ok(_fakeUser);

  @override
  Future<Result<AuthUser, AuthFailure>> signUpWithEmail({
    required String email,
    required String password,
  }) async => const Ok(_fakeUser);

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithGoogle() async =>
      const Err(OAuthFailed());

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithApple() async =>
      const Err(OAuthFailed());

  @override
  Future<Result<void, AuthFailure>> signOut() async => const Ok(null);

  @override
  Future<Result<AuthUser, AuthFailure>> refreshSession() async =>
      const Ok(_fakeUser);
}

void main() {
  Widget buildApp() {
    return ProviderScope(
      overrides: [authPortProvider.overrideWithValue(_FakeSignedInAuthPort())],
      child: const MyApp(),
    );
  }

  testWidgets('Counter increments smoke test', (tester) async {
    // Test ortamının varsayılan locale'i tr olmayabilir —
    // localeResolutionCallback'i gerçekten sınamak için burada açıkça tr'ye
    // sabitliyoruz. WidgetsApp locale çözümlemesini
    // `platformDispatcher.locales` (çoğul) listesinden yapıyor, `.locale`
    // (tekil) değil — o yüzden `localesTestValue` gerekiyor.
    tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(buildApp());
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

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(
      find.text('You have pushed the button this many times:'),
      findsOneWidget,
    );
    expect(find.text('Butona bu kadar kez bastınız:'), findsNothing);
  });
}
