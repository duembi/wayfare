import 'dart:convert';

import 'package:routes/features/sync/data/outbox_repository.dart';

/// Bir outbox işlem türünü gerçekten yürüten fonksiyon — sunucuya gerçek
/// isteği atar, başarısızlıkta exception fırlatır (yakalanıp
/// [OutboxRepository.markFailed]'e çevrilir).
typedef OutboxOperationHandler =
    Future<void> Function(
      Map<String, dynamic> payload,
    );

/// Outbox deseninin motoru (Sprint 1.4): bağlantı geldiğinde bekleyen
/// girdileri sırayla (FIFO) işler. Hangi `operationType`'ın nasıl
/// yürütüleceğini bilmez — [handlers] map'i ile dışarıdan enjekte edilir,
/// böylece bu sınıf hiçbir Supabase/HTTP detayı içermez, sadece kuyruk
/// mantığını yönetir.
final class OutboxSyncService {
  /// [OutboxSyncService] oluşturur.
  OutboxSyncService({required this.repository, required this.handlers});

  /// Kuyruk erişimi.
  final OutboxRepository repository;

  /// `operationType` -> yürütücü.
  final Map<String, OutboxOperationHandler> handlers;

  bool _isSyncing = false;

  /// Bekleyen tüm girdileri sırayla işlemeyi dener. Aynı anda birden
  /// fazla çağrı (ör. bağlantı hızlı açılıp kapanırsa) üst üste
  /// binmesin diye basit bir reentrancy kilidi var.
  Future<void> syncPending() async {
    if (_isSyncing) return;
    _isSyncing = true;
    try {
      final entries = await repository.pendingEntries();
      for (final entry in entries) {
        final handler = handlers[entry.operationType];
        if (handler == null) {
          await repository.markFailed(
            entry.id,
            'Bilinmeyen işlem türü: ${entry.operationType}',
          );
          continue;
        }

        try {
          final payload = jsonDecode(entry.payloadJson) as Map<String, dynamic>;
          await handler(payload);
          await repository.markSucceeded(entry.id);
        } on Object catch (e) {
          await repository.markFailed(entry.id, e.toString());
        }
      }
    } finally {
      _isSyncing = false;
    }
  }
}
