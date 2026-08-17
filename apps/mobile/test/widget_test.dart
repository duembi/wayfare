import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/discovery/application/discovery_providers.dart';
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

/// Sabit (boş veya sabit) sonuç döndüren sahte port — Sprint 2.1'in keşif
/// ekranını `Supabase.instance.client`'ı hiç initialize etmeden (bu
/// testler main.dart'ı Supabase.initialize() ÇAĞIRMADAN pump ediyor)
/// test edebilmek için.
final class _FakeRoutesPort implements RoutesPort {
  const _FakeRoutesPort(this._results);

  final List<RouteSummary> _results;

  @override
  Future<Result<List<RouteSummary>, RoutesFailure>> discoverRoutes({
    required LatLng near,
    TravelMode? mode,
    Set<RouteCategory> categories = const {},
    int limit = 20,
    int offset = 0,
  }) async {
    final filtered = _results.where((route) {
      if (mode != null && route.mode != mode) return false;
      if (categories.isNotEmpty && !categories.any(route.categories.contains)) {
        return false;
      }
      return true;
    }).toList();
    return Ok(filtered);
  }
}

void main() {
  Future<Widget> buildAuthenticatedApp({
    List<RouteSummary> discoveryResults = const [],
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    return ProviderScope(
      overrides: [
        authPortProvider.overrideWithValue(_FakeSignedInAuthPort()),
        locationPortProvider.overrideWithValue(_FakeGrantedLocationPort()),
        routesPortProvider.overrideWithValue(
          _FakeRoutesPort(discoveryResults),
        ),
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

  testWidgets(
    'harita ekranındaki "keşfet" düğmesi keşif ekranını açar, sonuç yoksa '
    'boş durumu gösterir, filtre çipine dokunmak çökmez (Sprint 2.1)',
    (tester) async {
      // l10n string'lerini sınadığımız için (route title gibi
      // lokale-bağımsız bir şey değil) locale'i açıkça sabitliyoruz — bkz.
      // aşağıdaki "Türkçe (varsayılan)" testinin aynı gerekçeli notu.
      tester.binding.platformDispatcher.localesTestValue = const [Locale('tr')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(await buildAuthenticatedApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.explore));
      await tester.pumpAndSettle();

      expect(find.text('Keşfet'), findsWidgets);
      expect(find.text('Bu filtrelerle rota bulunamadı'), findsOneWidget);

      // Bir mod çip'ine dokunmak (filtreyi değiştirip yeniden sorgulamak)
      // widget ağacını çökertmemeli.
      await tester.tap(find.text('Yürüyüş'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'keşif ekranı gerçek bir sonucu kart olarak gösterir (Sprint 2.1)',
    (tester) async {
      await tester.pumpWidget(
        await buildAuthenticatedApp(
          discoveryResults: [
            RouteSummary(
              id: 'route-1',
              title: 'Test rotası',
              categories: const [RouteCategory.nature],
              mode: TravelMode.walk,
              lengthM: 1200,
              estDurationS: 900,
              elevationGainM: 30,
              starCount: 0,
              commentCount: 0,
              completionCount: 0,
              distanceM: 250,
              previewGeoJson: '{}',
              createdAt: DateTime(2026),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.explore));
      await tester.pumpAndSettle();

      expect(find.text('Test rotası'), findsOneWidget);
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
