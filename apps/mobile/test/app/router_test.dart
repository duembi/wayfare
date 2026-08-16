import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/app/router.dart';
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/auth/application/auth_providers.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fakeUser = AuthUser(id: 'test-user', email: 'test@example.com');

/// Testin kontrolünde: `emitSignedIn`/`emitSignedOut` çağrılana kadar hiçbir
/// şey yayınlamaz — router'ın redirect guard'ının, oturum durumu
/// DEĞİŞTİĞİNDE gerçekten tepki verdiğini (statik bir sahte değil) test
/// edebilmek için.
final class _ControllableAuthPort implements AuthPort {
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _current;

  void emitSignedIn() {
    _current = _fakeUser;
    _controller.add(_fakeUser);
  }

  void emitSignedOut() {
    _current = null;
    _controller.add(null);
  }

  // Gerçek Supabase (Supabase.initialize() üzerinden) abone olunduğunda
  // AuthChangeEvent.initialSession ile mevcut durumu hemen yayınlar (bkz.
  // supabase_flutter'ın SupabaseAuth.initialize()'ı) — authStateProvider bu
  // yüzden sonsuza kadar "loading" kalmıyor. Bu sahte port de aynı davranışı
  // taklit eder, yoksa HomeScreen'in yükleniyor göstergesi hiç bitmez.
  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _current;

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    emitSignedIn();
    return const Ok(_fakeUser);
  }

  @override
  Future<Result<AuthUser, AuthFailure>> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    emitSignedIn();
    return const Ok(_fakeUser);
  }

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithGoogle() async =>
      const Err(OAuthFailed());

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithApple() async =>
      const Err(OAuthFailed());

  @override
  Future<Result<void, AuthFailure>> signOut() async {
    emitSignedOut();
    return const Ok(null);
  }

  @override
  Future<Result<AuthUser, AuthFailure>> refreshSession() async =>
      const Ok(_fakeUser);
}

/// Bu dosya auth kademesini test ediyor, konum kademesini değil — izin
/// zaten verilmiş gibi davranan sabit bir sahte kullanarak ikinci kademeyi
/// devre dışı bırakıyor. Gerçek `GeolocatorLocationAdapter` burada
/// kullanılırsa `Geolocator.isLocationServiceEnabled()` platform kanalı
/// olmadığı için `pumpAndSettle` sonsuza kadar bekler (canlı doğrulandı).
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
  late _ControllableAuthPort authPort;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    authPort = _ControllableAuthPort();
    container = ProviderContainer(
      overrides: [
        authPortProvider.overrideWithValue(authPort),
        locationPortProvider.overrideWithValue(_FakeGrantedLocationPort()),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
  });

  tearDown(() => container.dispose());

  /// Riverpod 3 provider'ları varsayılan olarak dinleyicisiz kalınca dispose
  /// olur. Gerçek uygulamada `MyApp` (main.dart) `ref.watch(routerProvider)`
  /// ile router'ı canlı tutuyor; bu widget ağacının dışından okuyan testte
  /// aynı canlılığı elle sağlamak gerekiyor, yoksa authStateProvider yayın
  /// güncellemelerini işlemeyi bırakıyor (canlı olarak doğrulandı — bkz.
  /// commit mesajı).
  GoRouter buildKeptAliveRouter() {
    final router = container.read(routerProvider);
    container.listen(authStateProvider, (_, _) {});
    return router;
  }

  Widget buildRouterApp(GoRouter router) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
  }

  testWidgets(
    "oturum yokken / adresine deep link ile gidilemez, /sign-in'e düşer",
    (tester) async {
      final router = buildKeptAliveRouter();
      await tester.pumpWidget(buildRouterApp(router));
      await tester.pumpAndSettle();

      // Henüz oturum açılmadı — redirect guard zaten /sign-in'de tutuyor
      // olmalı (initialLocation '/' idi).
      expect(router.state.matchedLocation, '/sign-in');

      // "Deep link" simülasyonu: korumalı rotaya doğrudan gitmeyi dene.
      router.go('/');
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/sign-in');
    },
  );

  testWidgets(
    'giriş yapılınca / adresine erişilebilir, çıkış sonrası tekrar engellenir',
    (tester) async {
      final router = buildKeptAliveRouter();
      await tester.pumpWidget(buildRouterApp(router));
      await tester.pumpAndSettle();

      authPort.emitSignedIn();
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/');

      // Çıkış sonrası — korumalı ekrana deep link ile gidilemiyor
      // (Sprint 1.1 kabul kriteri).
      authPort.emitSignedOut();
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/sign-in');

      router.go('/');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/sign-in');
    },
  );
}
