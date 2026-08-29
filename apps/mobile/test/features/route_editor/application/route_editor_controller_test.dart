import 'dart:io';

import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/features/route_editor/application/draft_id.dart';
import 'package:routes/features/route_editor/application/route_editor_controller.dart';
import 'package:routes/features/route_editor/application/route_editor_providers.dart';
import 'package:routes/features/route_editor/data/route_draft_database.dart';
import 'package:routes/features/route_editor/data/route_draft_repository.dart';
import 'package:routes/features/sync/application/outbox_sync_service.dart';
import 'package:routes/features/sync/application/sync_providers.dart';
import 'package:routes/features/sync/data/app_database.dart';
import 'package:routes/features/sync/data/outbox_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_routing_port.dart';

void main() {
  late Directory tempDir;
  late RouteDraftDatabase db;
  late RouteDraftRepository repo;
  // Bu dosyanın testleri outbox senkronunu test ETMİYOR — sadece
  // `_enqueueSyncIfPossible`'ın gerçek path_provider/Supabase'e
  // dokunmadan, LOKAL olarak sorunsuz çalıştığını doğrulamak için gerçek
  // (ama izole, geçici dosyalı) bir AppDatabase + boş handler map'li bir
  // OutboxSyncService veriliyor — handler bulunamayınca `markFailed`'e
  // düşer, hiç exception FIRLATMAZ (bkz. OutboxSyncService.syncPending).
  late AppDatabase outboxDb;
  late FakeRoutingPort fakeRouting;
  late SharedPreferences prefs;
  late ProviderContainer container;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('route_editor_test');
    db = RouteDraftDatabase(
      NativeDatabase.createInBackground(
        File(p.join(tempDir.path, 'test.sqlite')),
      ),
    );
    repo = RouteDraftRepository(db);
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
        routeDraftRepositoryProvider.overrideWithValue(repo),
        routeEditorDebounceDelayProvider.overrideWithValue(
          const Duration(milliseconds: 10),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        outboxRepositoryProvider.overrideWithValue(outboxRepo),
        outboxSyncServiceProvider.overrideWithValue(
          OutboxSyncService(repository: outboxRepo, handlers: const {}),
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  tearDown(() async {
    await db.close();
    await outboxDb.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  // `_afterMutation` fire-and-forget'tir (üretimde bilerek — mutasyonlar
  // UI'ı bloklamaz). Testte bunu awaitlemek için iki aşama gerekiyor: önce
  // debounce zamanlayıcısının GERÇEKTEN ateşlenmesini beklemek, SONRA
  // controller'ın kendi `pendingWork`'ünü awaitlemek — asıl işin (Valhalla +
  // Drift) gerçekten bittiğinden rastgele bir toplam süre TAHMİN etmeden
  // emin oluyoruz. İlk sürüm sabit bir gecikme (30ms) bekliyordu — bu,
  // yüklü/paylaşımlı bir CI runner'ında debounce'un (10ms) GERÇEK zamanda
  // ateşlenmesi için yetersiz kalabiliyordu (bkz. docs/backlog.md'deki
  // route_editor_controller_test.dart flakiness kaydı — GERÇEK GitHub
  // Actions'ta tekrarlayan, yerelde HİÇ tekrarlanmayan bir başarısızlık).
  // Artık debounce delay'in (10ms) KAT KAT üzerinde, yüklü bir CI
  // runner'ının olağan jitter'ını yutacak kadar cömert bir sabit pay
  // (300ms) bekliyor — 30ms önceki değer, gerçek CI'da yetersiz kaldığı
  // GERÇEKTEN gözlemlendiği için büyütüldü.
  Future<void> settleDebounce(RouteEditorController notifier) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await notifier.pendingWork;
  }

  test('2den az waypoint route istemez, plan null kalır', () async {
    final notifier = container.read(routeEditorControllerProvider.notifier)
      ..addWaypoint(const LatLng(latitude: 1, longitude: 1));
    await settleDebounce(notifier);

    expect(fakeRouting.callCount, 0);
    expect(container.read(routeEditorControllerProvider).plan, isNull);
  });

  test(
    '2 waypoint eklenince debounce sonrası tek bir route isteği atılır',
    () async {
      final notifier = container.read(routeEditorControllerProvider.notifier)
        ..addWaypoint(const LatLng(latitude: 1, longitude: 1))
        ..addWaypoint(const LatLng(latitude: 2, longitude: 2));
      await settleDebounce(notifier);

      // debounce coalesce eder: iki ekleme de tek istekte birleşmeli.
      expect(fakeRouting.callCount, 1);
      expect(container.read(routeEditorControllerProvider).plan, isNotNull);
    },
  );

  test(
    'hızlı ardışık mutasyonlar debounce ile TEK route isteğine iner',
    () async {
      final notifier = container.read(routeEditorControllerProvider.notifier)
        ..addWaypoint(const LatLng(latitude: 1, longitude: 1))
        ..addWaypoint(const LatLng(latitude: 2, longitude: 2))
        ..addWaypoint(const LatLng(latitude: 3, longitude: 3))
        ..addWaypoint(const LatLng(latitude: 4, longitude: 4));
      await settleDebounce(notifier);

      expect(fakeRouting.callCount, 1);
      expect(
        container.read(routeEditorControllerProvider).waypoints,
        hasLength(4),
      );
    },
  );

  test("undo son waypoint'i kaldırır, redo geri getirir", () async {
    final notifier = container.read(routeEditorControllerProvider.notifier)
      ..addWaypoint(const LatLng(latitude: 1, longitude: 1));
    await settleDebounce(notifier);
    expect(
      container.read(routeEditorControllerProvider).waypoints,
      hasLength(1),
    );

    notifier.undo();
    expect(container.read(routeEditorControllerProvider).waypoints, isEmpty);

    notifier.redo();
    expect(
      container.read(routeEditorControllerProvider).waypoints,
      hasLength(1),
    );

    // undo/redo da _afterMutation'ı (dolayısıyla debounce'u) tetikler —
    // testin kendisi bunu awaitlemeden bitmesi, tearDown()'ın container'ı
    // dispose etmesinden ÖNCE gerçek bir Timer'ın askıda kalmasına yol
    // açıyordu (bkz. settleDebounce'ın yukarıdaki doc'u — AYNI sınıf hata).
    await settleDebounce(notifier);
  });

  test("deleteWaypoint doğru waypoint'i kaldırır", () async {
    final notifier = container.read(routeEditorControllerProvider.notifier)
      ..addWaypoint(const LatLng(latitude: 1, longitude: 1))
      ..addWaypoint(const LatLng(latitude: 2, longitude: 2));
    await settleDebounce(notifier);

    final targetId = container
        .read(routeEditorControllerProvider)
        .waypoints
        .first
        .id;
    notifier.deleteWaypoint(targetId);
    await settleDebounce(notifier);

    final remaining = container.read(routeEditorControllerProvider).waypoints;
    expect(remaining, hasLength(1));
    expect(remaining.single.location.latitude, 2);
  });

  test("moveWaypoint doğru waypoint'in konumunu değiştirir", () async {
    final notifier = container.read(routeEditorControllerProvider.notifier)
      ..addWaypoint(const LatLng(latitude: 1, longitude: 1));
    await settleDebounce(notifier);

    final id = container
        .read(routeEditorControllerProvider)
        .waypoints
        .single
        .id;
    notifier.moveWaypoint(
      id,
      from: const LatLng(latitude: 1, longitude: 1),
      to: const LatLng(latitude: 9, longitude: 9),
    );
    await settleDebounce(notifier);

    final moved = container
        .read(routeEditorControllerProvider)
        .waypoints
        .single;
    expect(moved.id, id);
    expect(moved.location.latitude, 9);
  });

  test("mutasyonlar debounce sonrası taslağı Drift'e kaydeder", () async {
    final notifier = container.read(routeEditorControllerProvider.notifier)
      ..addWaypoint(const LatLng(latitude: 1, longitude: 1))
      ..addWaypoint(const LatLng(latitude: 2, longitude: 2));
    await settleDebounce(notifier);

    final saved = await repo.loadDraft(notifier.draftId);
    expect(saved, isNotNull);
    expect(saved!.waypoints, hasLength(2));
  });

  test('var olan taslak açılışta yüklenir', () async {
    // Aynı SharedPreferences örneğini paylaştığımız için, burada
    // taslağı kaydetmeden ÖNCE çözümlenen kimlik, aşağıda yeni
    // controller açılışında AYNI kimlik olarak geri okunacak — gerçek
    // bir "önceki oturumdan kalan taslak" senaryosu.
    final existingDraftId = await readOrCreateDraftId(prefs);
    await repo.saveDraft(
      draftId: existingDraftId,
      mode: TravelMode.bike,
      waypoints: const [
        Waypoint(id: 'w1', location: LatLng(latitude: 5, longitude: 5)),
      ],
      title: 'kayıtlı taslak',
    );

    // Yeni bir container — build() taslağı yüklemeli. Aynı `prefs`
    // örneği paylaşılıyor (gerçek bir uygulama yeniden başlatmasında
    // SharedPreferences diskte kalıcı olduğu gibi).
    final freshContainer = ProviderContainer(
      overrides: [
        routingPortProvider.overrideWithValue(fakeRouting),
        routeDraftRepositoryProvider.overrideWithValue(repo),
        routeEditorDebounceDelayProvider.overrideWithValue(
          const Duration(milliseconds: 10),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(freshContainer.dispose);

    // İlk read() build()'ı tetikler ve _initialLoad'ı başlatır — onu
    // deterministik olarak awaitle, rastgele bir süre tahmin etme.
    final notifier = freshContainer.read(
      routeEditorControllerProvider.notifier,
    );
    await notifier.initialLoad;

    final state = freshContainer.read(routeEditorControllerProvider);
    expect(state.title, 'kayıtlı taslak');
    expect(state.mode, TravelMode.bike);
    expect(state.waypoints, hasLength(1));
  });

  test(
    "Valhalla hata dönerse eski plan silinmez, hata state'e yansır",
    () async {
      final notifier = container.read(routeEditorControllerProvider.notifier)
        ..addWaypoint(const LatLng(latitude: 1, longitude: 1))
        ..addWaypoint(const LatLng(latitude: 2, longitude: 2));
      await settleDebounce(notifier);
      final planAfterSuccess = container
          .read(routeEditorControllerProvider)
          .plan;
      expect(planAfterSuccess, isNotNull);

      fakeRouting.nextResult = const Err(RoutingNetworkUnavailable());
      notifier.addWaypoint(const LatLng(latitude: 3, longitude: 3));
      await settleDebounce(notifier);

      final state = container.read(routeEditorControllerProvider);
      expect(state.routingFailure, isA<RoutingNetworkUnavailable>());
      expect(
        state.plan,
        same(planAfterSuccess),
        reason: 'eski plan korunmalı',
      );
    },
  );

  test(
    'replaceAllWaypoints mevcut waypoint listesini tamamen değiştirir '
    've undo geçmişini temizler (GPX içe aktarımı)',
    () async {
      final notifier = container.read(routeEditorControllerProvider.notifier)
        ..addWaypoint(const LatLng(latitude: 1, longitude: 1))
        ..addWaypoint(const LatLng(latitude: 2, longitude: 2));
      await settleDebounce(notifier);
      expect(notifier.canUndo, isTrue);

      const imported = [
        Waypoint(id: 'gpx-1', location: LatLng(latitude: 9, longitude: 9)),
        Waypoint(id: 'gpx-2', location: LatLng(latitude: 10, longitude: 10)),
        Waypoint(id: 'gpx-3', location: LatLng(latitude: 11, longitude: 11)),
      ];
      notifier.replaceAllWaypoints(imported);
      await settleDebounce(notifier);

      final state = container.read(routeEditorControllerProvider);
      expect(state.waypoints, imported);
      expect(
        notifier.canUndo,
        isFalse,
        reason:
            'importtan önceki komutlar artık geçersiz index/waypoint '
            'değerlerine işaret edebileceğinden yığın temizlenmeli',
      );
      expect(notifier.canRedo, isFalse);
    },
  );
}
