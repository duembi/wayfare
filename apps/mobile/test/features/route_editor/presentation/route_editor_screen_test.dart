import 'dart:io';

import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/features/navigation/application/navigation_providers.dart';
import 'package:routes/features/route_editor/application/route_editor_controller.dart';
import 'package:routes/features/route_editor/application/route_editor_providers.dart';
import 'package:routes/features/route_editor/data/route_draft_database.dart';
import 'package:routes/features/route_editor/data/route_draft_repository.dart';
import 'package:routes/features/route_editor/presentation/route_editor_screen.dart';
import 'package:routes/features/sync/application/outbox_sync_service.dart';
import 'package:routes/features/sync/application/sync_providers.dart';
import 'package:routes/features/sync/data/app_database.dart';
import 'package:routes/features/sync/data/outbox_repository.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../application/fake_routing_port.dart';

/// [LocationPort]'un ekranın hiç çağırmadığı metotları
/// `UnimplementedError` fırlatan sahtesi — `NavigationController`'ın
/// `positionStream()`'i dinlemesi dışında bu testlerde konum akışıyla
/// hiç ilgilenilmiyor.
final class _NoOpLocationPort implements LocationPort {
  @override
  Stream<LatLng> positionStream() => const Stream.empty();

  @override
  Future<LocationPermissionStatus> checkPermission() =>
      throw UnimplementedError();

  @override
  Future<LocationPermissionStatus> requestPermission() =>
      throw UnimplementedError();

  @override
  Future<bool> openAppSettings() => throw UnimplementedError();

  @override
  Future<bool> openLocationSettings() => throw UnimplementedError();

  @override
  Future<LatLng> getCurrentPosition() => throw UnimplementedError();
}

/// [BackgroundLocationPort]'un no-op sahtesi — `NavigationController.start`
/// artık `LocationPort` yerine BUNU dinliyor (bkz.
/// `navigation_providers.dart`'taki `backgroundLocationPortProvider`
/// doc'u); bu testler konum akışıyla değil sadece `start()`'ın çökmeden
/// `/navigation`'a yönlendirdiğiyle ilgilendiğinden `_NoOpLocationPort`
/// ile AYNI desen.
final class _NoOpBackgroundLocationPort implements BackgroundLocationPort {
  @override
  Stream<LatLng> positionStream({
    BackgroundLocationConfig config = const BackgroundLocationConfig(),
  }) => const Stream.empty();

  @override
  Future<BackgroundLocationPermissionStatus> checkPermission() =>
      throw UnimplementedError();

  @override
  Future<BackgroundLocationPermissionStatus> requestPermission() async =>
      const BackgroundLocationPermissionDenied();

  @override
  Future<bool> openAppSettings() => throw UnimplementedError();

  @override
  Future<bool> openLocationSettings() => throw UnimplementedError();
}

/// Hiçbir şey konuşmayan sahte [TtsPort] — bu testler TTS içeriğiyle
/// ilgilenmiyor, sadece `NavigationController.start`'ın çökmeden
/// çalıştığını doğruluyor.
final class _NoOpTtsPort implements TtsPort {
  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> setLanguage(String languageCode) async {}

  @override
  Future<void> stop() async {}
}

void main() {
  late Directory tempDir;
  late RouteDraftDatabase draftDb;
  late RouteDraftRepository draftRepo;
  late AppDatabase outboxDb;
  late FakeRoutingPort fakeRouting;
  late SharedPreferences prefs;
  late ProviderContainer container;
  late GoRouter router;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('route_editor_screen_test');
    draftDb = RouteDraftDatabase(
      NativeDatabase.createInBackground(
        File(p.join(tempDir.path, 'draft.sqlite')),
      ),
    );
    draftRepo = RouteDraftRepository(draftDb);
    outboxDb = AppDatabase(
      NativeDatabase.createInBackground(
        File(p.join(tempDir.path, 'outbox.sqlite')),
      ),
    );
    final outboxRepo = OutboxRepository(outboxDb);
    fakeRouting = FakeRoutingPort();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();

    container = ProviderContainer(
      overrides: [
        routingPortProvider.overrideWithValue(fakeRouting),
        routeDraftRepositoryProvider.overrideWithValue(draftRepo),
        routeEditorDebounceDelayProvider.overrideWithValue(
          const Duration(milliseconds: 10),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        outboxRepositoryProvider.overrideWithValue(outboxRepo),
        outboxSyncServiceProvider.overrideWithValue(
          OutboxSyncService(repository: outboxRepo, handlers: const {}),
        ),
        locationPortProvider.overrideWithValue(_NoOpLocationPort()),
        backgroundLocationPortProvider.overrideWithValue(
          _NoOpBackgroundLocationPort(),
        ),
        ttsPortProvider.overrideWithValue(_NoOpTtsPort()),
      ],
    );
    addTearDown(container.dispose);

    router = GoRouter(
      initialLocation: '/route-editor',
      routes: [
        GoRoute(
          path: '/route-editor',
          builder: (context, state) => const RouteEditorScreen(),
        ),
        // Gerçek NavigationScreen'i kurmak (TTS locale çözümü,
        // AppLocalizations lookup vb.) bu testlerin konusu değil — sadece
        // "navigasyona başla" butonunun `/navigation`'a GERÇEKTEN
        // yönlendirdiğini doğrulamak için minimal bir yer tutucu yeterli.
        GoRoute(
          path: '/navigation',
          builder: (context, state) =>
              const Scaffold(body: Text('nav-screen-placeholder')),
        ),
      ],
    );
  });

  tearDown(() async {
    await draftDb.close();
    await outboxDb.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  Widget wrap() {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }

  // `find.byTooltip` eşleşen `Tooltip`/`RawTooltip` sarmalayıcısını
  // döndürür, altındaki `IconButton`'ı değil — `onPressed`'i (enabled/
  // disabled) doğrulamak için ikona göre doğrudan `IconButton`'ı bul.
  Finder startNavigationButtonFinder() =>
      find.widgetWithIcon(IconButton, Icons.navigation_outlined);

  testWidgets(
    "plan yokken 'Navigasyona başla' butonu devre dışı",
    (tester) async {
      await tester.pumpWidget(wrap());
      await tester.pump();

      final button = tester.widget<IconButton>(startNavigationButtonFinder());
      expect(button.onPressed, isNull);
    },
  );

  testWidgets(
    "plan hazır olunca 'Navigasyona başla' butonu aktifleşir",
    (tester) async {
      await tester.pumpWidget(wrap());
      await tester.pump();

      container.read(routeEditorControllerProvider.notifier)
        ..addWaypoint(const LatLng(latitude: 1, longitude: 1))
        ..addWaypoint(const LatLng(latitude: 2, longitude: 2));

      // Debounce (10ms testte) + Valhalla sahte isteği ateşlensin.
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpAndSettle();

      expect(container.read(routeEditorControllerProvider).plan, isNotNull);

      final button = tester.widget<IconButton>(startNavigationButtonFinder());
      expect(button.onPressed, isNotNull);
    },
  );

  testWidgets(
    "'Navigasyona başla'ya dokunmak navigasyonu başlatır ve /navigation'a "
    'yönlendirir, çökmez',
    (tester) async {
      await tester.pumpWidget(wrap());
      await tester.pump();

      container.read(routeEditorControllerProvider.notifier)
        ..addWaypoint(const LatLng(latitude: 1, longitude: 1))
        ..addWaypoint(const LatLng(latitude: 2, longitude: 2));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpAndSettle();

      await tester.tap(startNavigationButtonFinder());
      await tester.pumpAndSettle();

      expect(
        container.read(navigationControllerProvider),
        isA<NavActive>(),
        reason: 'NavigationController.start() gerçekten çağrılmış olmalı',
      );
      expect(find.text('nav-screen-placeholder'), findsOneWidget);
    },
  );
}
