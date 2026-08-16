import 'dart:io';

import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:routes/features/route_editor/data/route_draft_database.dart';
import 'package:routes/features/route_editor/data/route_draft_repository.dart';

void main() {
  late Directory tempDir;
  late File dbFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('route_draft_test');
    dbFile = File(p.join(tempDir.path, 'test.sqlite'));
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  RouteDraftRepository openRepo() {
    return RouteDraftRepository(
      RouteDraftDatabase(NativeDatabase.createInBackground(dbFile)),
    );
  }

  const waypoints = [
    Waypoint(id: 'w1', location: LatLng(latitude: 40.98, longitude: 29.02)),
    Waypoint(id: 'w2', location: LatLng(latitude: 41.04, longitude: 29)),
  ];

  test('kaydedilen taslak aynı oturumda geri yüklenebilir', () async {
    final repo = openRepo();
    await repo.saveDraft(
      draftId: 'd1',
      title: 'Kadıköy sahil',
      mode: TravelMode.walk,
      waypoints: waypoints,
    );

    final draft = await repo.loadDraft('d1');
    expect(draft, isNotNull);
    expect(draft!.title, 'Kadıköy sahil');
    expect(draft.mode, TravelMode.walk);
    expect(draft.waypoints, waypoints);
  });

  test('olmayan taslak için null döner', () async {
    final repo = openRepo();
    expect(await repo.loadDraft('yok'), isNull);
  });

  // Sprint 1.3 kabul kriteri: "uygulama kapanırsa kaybolmasın". Bunu gerçekten
  // kanıtlamak için AYNI dosyaya iki AYRI RouteDraftDatabase örneği açılıyor
  // — biri yazıp kapanıyor, diğeri sıfırdan açılıp okuyor. Bellek içi bir
  // veritabanıyla bu test anlamsız olurdu (hafıza zaten kalıcı görünür).
  test(
    'uygulama yeniden başlatma simülasyonu: taslak yeni bir veritabanı '
    'örneğinden okunabilir',
    () async {
      final firstDb = RouteDraftDatabase(
        NativeDatabase.createInBackground(dbFile),
      );
      final firstRepo = RouteDraftRepository(firstDb);
      await firstRepo.saveDraft(
        draftId: 'd1',
        title: 'Kadıköy sahil',
        mode: TravelMode.bike,
        waypoints: waypoints,
      );
      await firstDb.close();

      final secondDb = RouteDraftDatabase(
        NativeDatabase.createInBackground(dbFile),
      );
      final secondRepo = RouteDraftRepository(secondDb);
      final draft = await secondRepo.loadDraft('d1');

      expect(draft, isNotNull);
      expect(draft!.title, 'Kadıköy sahil');
      expect(draft.mode, TravelMode.bike);
      expect(draft.waypoints, waypoints);

      await secondDb.close();
    },
  );

  test(
    "aynı taslağı tekrar kaydetmek waypoint'leri değiştirir, birikmez",
    () async {
      final repo = openRepo();
      await repo.saveDraft(
        draftId: 'd1',
        mode: TravelMode.walk,
        waypoints: waypoints,
      );

      const replaced = [
        Waypoint(id: 'w3', location: LatLng(latitude: 1, longitude: 1)),
      ];
      await repo.saveDraft(
        draftId: 'd1',
        mode: TravelMode.walk,
        waypoints: replaced,
      );

      final draft = await repo.loadDraft('d1');
      expect(draft!.waypoints, replaced);
    },
  );

  test('createdAt güncellemeler arasında korunur', () async {
    final db = RouteDraftDatabase(NativeDatabase.createInBackground(dbFile));
    final repo = RouteDraftRepository(db);

    await repo.saveDraft(
      draftId: 'd1',
      mode: TravelMode.walk,
      waypoints: waypoints,
    );
    final firstRow = await (db.select(
      db.routeDrafts,
    )..where((d) => d.id.equals('d1'))).getSingle();

    await repo.saveDraft(
      draftId: 'd1',
      mode: TravelMode.walk,
      waypoints: waypoints,
      title: 'güncellendi',
    );
    final secondRow = await (db.select(
      db.routeDrafts,
    )..where((d) => d.id.equals('d1'))).getSingle();

    // updatedAt'in gerçekten değiştiğini ölçmek duvar-saati zamanlamasına
    // bağımlı olurdu (drift DateTime'ı saniye hassasiyetinde saklıyor —
    // milisaniyelik bir bekleme testte gözlemlenebilir bir fark
    // garantilemez). Bunun yerine asıl davranışsal garantiyi doğrudan test
    // et: ikinci kayıt gerçekten bir GÜNCELLEME oldu (başlık değişti), ilk
    // kayıt yeni bir satır AÇMADI (createdAt aynı kaldı).
    expect(secondRow.createdAt, firstRow.createdAt);
    expect(secondRow.title, 'güncellendi');

    await db.close();
  });

  test(
    'taslak silinince ilişkili waypoint satırları da silinir (cascade)',
    () async {
      final db = RouteDraftDatabase(NativeDatabase.createInBackground(dbFile));
      final repo = RouteDraftRepository(db);
      await repo.saveDraft(
        draftId: 'd1',
        mode: TravelMode.walk,
        waypoints: waypoints,
      );

      await repo.deleteDraft('d1');

      expect(await repo.loadDraft('d1'), isNull);
      final remainingWaypoints = await db.select(db.routeDraftWaypoints).get();
      expect(remainingWaypoints, isEmpty);

      await db.close();
    },
  );
}
