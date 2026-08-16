import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:routes/features/sync/data/app_database.dart';

// ŞİFRELEME BURADA TEST EDİLMİYOR: native build hook'ları `flutter test`
// altında tetiklenmiyor (gerçek bir izole `dart run` betiğiyle doğrulandı —
// bkz. AppDatabase'in doc yorumu), bu yüzden burada açılan veritabanı düz
// (şifrelenmemiş) SQLite'tır. Bu dosya sadece şema/CRUD doğruluğunu test
// eder — şifreleme mekanizmasının kendisi ayrı, gerçek bir `dart run`
// probuyla doğrulandı, burada tekrar iddia edilmiyor.
void main() {
  late Directory tempDir;
  late AppDatabase db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('app_database_test');
    db = AppDatabase(
      NativeDatabase.createInBackground(
        File(p.join(tempDir.path, 'test.sqlite')),
      ),
    );
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  group('RoutesCache', () {
    test('bir rota önbelleğe alınıp geri okunabilir', () async {
      final now = DateTime.now();
      await db
          .into(db.routesCache)
          .insert(
            RoutesCacheCompanion.insert(
              id: 'r1',
              title: 'Kadıköy sahil',
              mode: 'walk',
              distanceM: 1500,
              updatedAt: now,
              cachedAt: now,
            ),
          );

      final row = await (db.select(
        db.routesCache,
      )..where((r) => r.id.equals('r1'))).getSingle();
      expect(row.title, 'Kadıköy sahil');
      expect(row.distanceM, 1500);
      expect(row.starCount, 0, reason: 'varsayılan 0 olmalı');
    });

    test(
      'bir rota silinince önizleme noktaları da silinir (cascade)',
      () async {
        final now = DateTime.now();
        await db
            .into(db.routesCache)
            .insert(
              RoutesCacheCompanion.insert(
                id: 'r1',
                title: 'test',
                mode: 'walk',
                distanceM: 100,
                updatedAt: now,
                cachedAt: now,
              ),
            );
        await db
            .into(db.routesCachePoints)
            .insert(
              RoutesCachePointsCompanion.insert(
                id: 'p1',
                routeId: 'r1',
                orderIndex: 0,
                latitude: 1,
                longitude: 1,
              ),
            );

        await (db.delete(db.routesCache)..where((r) => r.id.equals('r1'))).go();

        final remaining = await db.select(db.routesCachePoints).get();
        expect(remaining, isEmpty);
      },
    );
  });

  group('TracePoints', () {
    test('aynı oturumun noktaları birlikte sorgulanabilir', () async {
      final now = DateTime.now();
      await db.batch((batch) {
        batch.insertAll(db.tracePoints, [
          TracePointsCompanion.insert(
            id: 't1',
            sessionId: 's1',
            latitude: 1,
            longitude: 1,
            recordedAt: now,
          ),
          TracePointsCompanion.insert(
            id: 't2',
            sessionId: 's1',
            latitude: 2,
            longitude: 2,
            recordedAt: now,
          ),
          TracePointsCompanion.insert(
            id: 't3',
            sessionId: 's2',
            latitude: 3,
            longitude: 3,
            recordedAt: now,
          ),
        ]);
      });

      final session1Points = await (db.select(
        db.tracePoints,
      )..where((t) => t.sessionId.equals('s1'))).get();
      expect(session1Points, hasLength(2));
    });
  });

  group('OutboxEntries', () {
    test('yeni bir kayıt varsayılan olarak pending durumundadır', () async {
      await db
          .into(db.outboxEntries)
          .insert(
            OutboxEntriesCompanion.insert(
              id: 'op1',
              operationType: 'publish_route',
              payloadJson: '{}',
              createdAt: DateTime.now(),
            ),
          );

      final row = await (db.select(
        db.outboxEntries,
      )..where((o) => o.id.equals('op1'))).getSingle();
      expect(row.status, 'pending');
      expect(row.retryCount, 0);
    });

    test(
      'aynı id ile ikinci ekleme çakışma hatası verir (idempotency)',
      () async {
        final entry = OutboxEntriesCompanion.insert(
          id: 'op1',
          operationType: 'publish_route',
          payloadJson: '{}',
          createdAt: DateTime.now(),
        );
        await db.into(db.outboxEntries).insert(entry);

        expect(
          () => db.into(db.outboxEntries).insert(entry),
          throwsA(anything),
          reason:
              'id idempotency key olduğu için birincil anahtar çakışması '
              'beklenir — bu, senkronun aynı işlemi iki kez KUYRUĞA ALMASINI '
              'engelleyen ilk savunma katmanı',
        );
      },
    );
  });
}
