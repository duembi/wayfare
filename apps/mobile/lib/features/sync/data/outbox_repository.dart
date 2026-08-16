import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:routes/features/sync/data/app_database.dart';

/// [AppDatabase]'in `outboxEntries` tablosu üzerinde çalışan repository —
/// sunum/uygulama katmanı Drift'in üretilmiş `Companion` tiplerini görmez.
final class OutboxRepository {
  /// [OutboxRepository] oluşturur.
  const OutboxRepository(this._db);

  final AppDatabase _db;

  /// Bir işlemi kuyruğa ekler. [id] idempotency key'dir — AYNI [id] ile
  /// tekrar çağrılırsa (ör. kullanıcı offline'ken aynı taslağı birden çok
  /// kez düzenlerse) var olan satır güncellenir, YENİ bir satır eklenmez —
  /// `createdAt` korunur (FIFO sırası bozulmasın), `status`/`retryCount`/
  /// `lastError` sıfırlanır (yeni veri, eski başarısızlık geçmişi artık
  /// ilgisiz).
  Future<void> enqueue({
    required String id,
    required String operationType,
    required Map<String, dynamic> payload,
  }) async {
    final existing = await (_db.select(
      _db.outboxEntries,
    )..where((o) => o.id.equals(id))).getSingleOrNull();

    await _db
        .into(_db.outboxEntries)
        .insertOnConflictUpdate(
          OutboxEntriesCompanion(
            id: Value(id),
            operationType: Value(operationType),
            payloadJson: Value(jsonEncode(payload)),
            createdAt: Value(existing?.createdAt ?? DateTime.now()),
            status: const Value('pending'),
            retryCount: const Value(0),
            lastError: const Value(null),
          ),
        );
  }

  /// Bekleyen (henüz senkronize edilmemiş veya son denemede başarısız
  /// olmuş) girdiler, en eskiden en yeniye (FIFO).
  Future<List<OutboxEntry>> pendingEntries() {
    return (_db.select(_db.outboxEntries)
          ..where((o) => o.status.isIn(const ['pending', 'failed']))
          ..orderBy([(o) => OrderingTerm.asc(o.createdAt)]))
        .get();
  }

  /// Başarıyla senkronize edilen bir girdiyi kuyruktan tamamen kaldırır.
  Future<void> markSucceeded(String id) {
    return (_db.delete(
      _db.outboxEntries,
    )..where((o) => o.id.equals(id))).go();
  }

  /// Bir denemenin başarısız olduğunu işaretler — girdi kuyrukta kalır,
  /// bir sonraki [pendingEntries] taramasında tekrar denenir.
  Future<void> markFailed(String id, String error) async {
    final existing = await (_db.select(
      _db.outboxEntries,
    )..where((o) => o.id.equals(id))).getSingleOrNull();
    if (existing == null) return;

    await (_db.update(
      _db.outboxEntries,
    )..where((o) => o.id.equals(id))).write(
      OutboxEntriesCompanion(
        status: const Value('failed'),
        retryCount: Value(existing.retryCount + 1),
        lastError: Value(error),
      ),
    );
  }
}
