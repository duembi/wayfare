import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fakeUser = AuthUser(id: 'test-user', email: 'test@example.com');

/// Sabit, zaten oturum açmış bir kullanıcı döndüren sahte port. Korumalı
/// ekranlar go_router'ın redirect guard'ının arkasında (bkz. app/router.dart)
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

/// Konum izninin zaten verilmiş olduğunu varsayan sahte port — MapScreen'e
/// (izin ekranından geçerek) ulaşabilmek için.
final class _FakeGrantedLocationPort implements LocationPort {
  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      const LocationPermissionGranted();

  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      const LocationPermissionGranted();

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<LatLng> getCurrentPosition() async =>
      const LatLng(latitude: 41, longitude: 29);

  @override
  Stream<LatLng> positionStream() => const Stream.empty();
}

void main() {
  Future<Widget> buildAuthenticatedApp() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    return ProviderScope(
      overrides: [
        authPortProvider.overrideWithValue(_FakeSignedInAuthPort()),
        locationPortProvider.overrideWithValue(_FakeGrantedLocationPort()),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const MyApp(),
    );
  }

  testWidgets(
    'oturum + konum izni olunca haritaya ulaşılır, "beni ortala" görünür '
    '(Sprint 1.2)',
    (tester) async {
      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.my_location), findsOneWidget);
    },
  );

  testWidgets('Türkçe (varsayılan) l10n metinleri render ediliyor', (
    tester,
  ) async {
    // localeResolutionCallback'i gerçekten sınamak için burada açıkça tr'ye
    // sabitliyoruz. WidgetsApp locale çözümlemesini
    // `platformDispatcher.locales` (çoğul) listesinden yapıyor, `.locale`
    // (tekil) değil — o yüzden `localesTestValue` gerekiyor.
    tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(await buildAuthenticatedApp());
    await tester.pumpAndSettle();

    expect(find.byTooltip('Beni ortala'), findsOneWidget);
  });

  testWidgets("Desteklenmeyen cihaz dili İngilizce'ye düşer", (
    tester,
  ) async {
    // fr desteklenen bir dil değil (sadece tr/en) — localeResolutionCallback
    // sessizce tr'ye değil, açıkça en'e düşmeli.
    tester.binding.platformDispatcher.localesTestValue = const [Locale('fr')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(await buildAuthenticatedApp());
    await tester.pumpAndSettle();

    expect(find.byTooltip('Center on me'), findsOneWidget);
    expect(find.byTooltip('Beni ortala'), findsNothing);
  });
}
