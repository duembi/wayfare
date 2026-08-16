import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:routes/features/sync/data/app_database.dart';
import 'package:routes/features/sync/data/outbox_repository.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late OutboxRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('outbox_repo_test');
    db = AppDatabase(
      NativeDatabase.createInBackground(
        File(p.join(tempDir.path, 'test.sqlite')),
      ),
    );
    repo = OutboxRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test("enqueue edilen girdi pendingEntries'te görünür", () async {
    await repo.enqueue(
      id: 'op1',
      operationType: 'upsert_draft_route',
      payload: {'title': 'test'},
    );

    final pending = await repo.pendingEntries();
    expect(pending, hasLength(1));
    expect(pending.single.id, 'op1');
    expect(pending.single.status, 'pending');
  });

  test(
    'aynı id ile tekrar enqueue, satırı GÜNCELLER, yenisini eklemez',
    () async {
      await repo.enqueue(
        id: 'op1',
        operationType: 'upsert_draft_route',
        payload: {'title': 'v1'},
      );
      await repo.enqueue(
        id: 'op1',
        operationType: 'upsert_draft_route',
        payload: {'title': 'v2'},
      );

      final pending = await repo.pendingEntries();
      expect(pending, hasLength(1));
      expect(pending.single.payloadJson, contains('v2'));
    },
  );

  test(
    "createdAt tekrar enqueue'de KORUNUR (FIFO sırası bozulmasın)",
    () async {
      await repo.enqueue(id: 'op1', operationType: 'x', payload: {});
      final firstCreatedAt = (await repo.pendingEntries()).single.createdAt;

      await repo.enqueue(id: 'op1', operationType: 'x', payload: {'v': 2});
      final secondCreatedAt = (await repo.pendingEntries()).single.createdAt;

      expect(secondCreatedAt, firstCreatedAt);
    },
  );

  test('markSucceeded girdiyi kuyruktan tamamen kaldırır', () async {
    await repo.enqueue(id: 'op1', operationType: 'x', payload: {});
    await repo.markSucceeded('op1');

    expect(await repo.pendingEntries(), isEmpty);
  });

  test(
    'markFailed durumu ve deneme sayısını günceller, kuyrukta bırakır',
    () async {
      await repo.enqueue(id: 'op1', operationType: 'x', payload: {});
      await repo.markFailed('op1', 'bağlantı hatası');

      final pending = await repo.pendingEntries();
      expect(pending, hasLength(1));
      expect(pending.single.status, 'failed');
      expect(pending.single.retryCount, 1);
      expect(pending.single.lastError, 'bağlantı hatası');
    },
  );

  test('pendingEntries hem pending hem failed durumundakileri döner', () async {
    await repo.enqueue(id: 'op1', operationType: 'x', payload: {});
    await repo.enqueue(id: 'op2', operationType: 'x', payload: {});
    await repo.markFailed('op2', 'hata');

    final pending = await repo.pendingEntries();
    expect(pending.map((e) => e.id), containsAll(['op1', 'op2']));
  });
}
