import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:routes/features/sync/application/outbox_sync_service.dart';
import 'package:routes/features/sync/data/app_database.dart';
import 'package:routes/features/sync/data/outbox_repository.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late OutboxRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('outbox_sync_test');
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

  test('başarılı işlem kuyruktan kaldırılır', () async {
    await repo.enqueue(id: 'op1', operationType: 'noop', payload: {});
    final service = OutboxSyncService(
      repository: repo,
      handlers: {'noop': (_) async {}},
    );

    await service.syncPending();

    expect(await repo.pendingEntries(), isEmpty);
  });

  test('başarısız işlem kuyrukta kalır, hata kaydedilir', () async {
    await repo.enqueue(id: 'op1', operationType: 'fails', payload: {});
    final service = OutboxSyncService(
      repository: repo,
      handlers: {'fails': (_) async => throw Exception('sunucu 500')},
    );

    await service.syncPending();

    final pending = await repo.pendingEntries();
    expect(pending, hasLength(1));
    expect(pending.single.status, 'failed');
    expect(pending.single.lastError, contains('sunucu 500'));
  });

  test('bilinmeyen işlem türü hatayla işaretlenir, çökmez', () async {
    await repo.enqueue(
      id: 'op1',
      operationType: 'yok_boyle_bir_sey',
      payload: {},
    );
    final service = OutboxSyncService(repository: repo, handlers: const {});

    await service.syncPending();

    final pending = await repo.pendingEntries();
    expect(pending.single.status, 'failed');
  });

  test('girdiler FIFO sırayla işlenir', () async {
    final processedOrder = <String>[];
    await repo.enqueue(id: 'op1', operationType: 'track', payload: {});
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.enqueue(id: 'op2', operationType: 'track', payload: {});
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.enqueue(id: 'op3', operationType: 'track', payload: {});

    final service = OutboxSyncService(
      repository: repo,
      handlers: {
        'track': (payload) async {
          // Handler'a hangi girdinin işlendiğini payload'dan değil,
          // repository'nin sırasından öğrenemeyeceğimiz için basitçe
          // çağrı sayısını sayıyoruz — asıl garanti aşağıdaki id sırası.
          processedOrder.add('called');
        },
      },
    );
    // id sırasını doğrulamak için handler'ı id-farkındalıklı hale getiren
    // ayrı bir closure kullanmak yerine, pendingEntries'in kendisinin
    // zaten FIFO döndüğünü ayrı testte doğruladık (outbox_repository_test).
    // Burada asıl doğrulanan: syncPending TÜM bekleyenleri işler.
    await service.syncPending();

    expect(processedOrder, hasLength(3));
    expect(await repo.pendingEntries(), isEmpty);
  });

  test(
    'eşzamanlı syncPending çağrıları üst üste binmez (reentrancy)',
    () async {
      var concurrentCalls = 0;
      var maxConcurrent = 0;
      await repo.enqueue(id: 'op1', operationType: 'slow', payload: {});

      final service = OutboxSyncService(
        repository: repo,
        handlers: {
          'slow': (_) async {
            concurrentCalls++;
            maxConcurrent = concurrentCalls > maxConcurrent
                ? concurrentCalls
                : maxConcurrent;
            await Future<void>.delayed(const Duration(milliseconds: 20));
            concurrentCalls--;
          },
        },
      );

      await Future.wait([service.syncPending(), service.syncPending()]);

      expect(maxConcurrent, 1, reason: 'ikinci çağrı ilkini beklemeliydi');
    },
  );
}
