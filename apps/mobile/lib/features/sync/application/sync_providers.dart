import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/sync/application/outbox_sync_service.dart';
import 'package:routes/features/sync/data/app_database.dart';
import 'package:routes/features/sync/data/outbox_repository.dart';

/// [ConnectivityPort]'un somut implementasyonu.
final connectivityPortProvider = Provider<ConnectivityPort>((ref) {
  return ConnectivityAdapter();
});

/// Güncel bağlantı durumu — UI'da bir gösterge için (Sprint 1.4: "Bağlantı
/// durumu göstergesi (UI'da açık, gizli değil)"). Anlık kontrolle başlar
/// (`isConnected()`), sonra değişiklikleri yayınlamaya devam eder — bu
/// sayede widget ilk build'te bile doğru durumu gösterir, "bağlantı
/// DEĞİŞENE kadar bilinmiyor" boşluğu olmaz.
final isConnectedProvider = StreamProvider<bool>((ref) async* {
  final connectivity = ref.watch(connectivityPortProvider);
  yield await connectivity.isConnected();
  yield* connectivity.onConnectivityChanged();
});

/// Uygulama genelinde tek bir [AppDatabase] örneği.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});

/// [OutboxRepository]'nin tek örneği.
final outboxRepositoryProvider = Provider<OutboxRepository>((ref) {
  return OutboxRepository(ref.watch(appDatabaseProvider));
});

/// bkz. [OutboxSyncService]. `'upsert_draft_route'` şu an tek kayıtlı
/// işlem türü — bir rota taslağını sunucudaki `routes` tablosuna
/// `status='draft'` olarak upsert eder (bkz. handler'ın kendi doc'u).
final outboxSyncServiceProvider = Provider<OutboxSyncService>((ref) {
  return OutboxSyncService(
    repository: ref.watch(outboxRepositoryProvider),
    handlers: {
      'upsert_draft_route': (payload) => _upsertDraftRoute(payload, ref),
    },
  );
});

/// Bir taslağı sunucuya senkronize eder. Sunucudaki `routes.geom` sütunu
/// `NOT NULL` — geometri PostgREST'e EWKT metni olarak gönderiliyor
/// (`SRID=4326;LINESTRING Z(...)`), gerçek yerel Supabase'e karşı
/// doğrulandı (RPC/fonksiyon GEREKMİYOR, PostGIS implicit cast'i kabul
/// ediyor). Z her nokta için 0 — Valhalla'nın per-nokta yükseklik verisi
/// şu an sadece toplam tırmanışa (`elevationGainM`) indirgeniyor, ayrıca
/// bu makinedeki lokal Valhalla tile setinde zaten hiç yükseklik verisi
/// yok (Sprint 1.3'te doğrulandı) — 0 kullanmak gerçek bir veri
/// kaybı DEĞİL, zaten var olmayan bir veriyi taklit etmemek.
///
/// ÇAKIŞMA POLİTİKASI (Sprint 1.4): bu işlem `resolveConflict`'i (bkz.
/// packages/core/lib/logic/conflict_resolution.dart) BİLEREK çağırmaz —
/// outbox'a kuyruklanan her `'upsert_draft_route'` taşınımının kullanıcının
/// O AN düzenlediği kendi taslağı olduğu VARSAYILIYOR (yani
/// `isOwnActiveDraft: true`, sonuç hep `ConflictWinner.local`).
/// `resolveConflict()`'i olduğu gibi buraya eklemek TEK BAŞINA hiçbir şey
/// düzeltmez — `isOwnActiveDraft: true` iken zaten koşulsuz
/// `ConflictWinner.local` döner; asıl sorun bu bayrağın doğrulanmadan
/// varsayılmasıydı (aşağıda ele alınıyor), fonksiyonun çağrılıp
/// çağrılmaması değil. `resolveConflict`, Faz 2'de başka kullanıcıların
/// rotaları `RoutesCache`'e çekilirken (gerçek bir çakışma ihtimali
/// olduğunda, isOwnActiveDraft: false) kullanılacak.
///
/// [security-auditor bulgusu, ORTA, DÜZELTİLDİ — bkz. docs/backlog.md]
/// `isOwnActiveDraft: true` varsayımı kodda GARANTİ EDİLMİYORDU. `draftId`
/// cihaz başına SharedPreferences'ta üretildiği için normal kurulumlarda
/// çakışmaz, ama OS düzeyi yedekleme/geri yükleme (iOS/Android, ikisi de
/// varsayılan açık) bekleyen bir outbox girdisini + draftId'yi BİREBİR
/// başka bir cihaza taşıyabilir — bu durumda burada yazılan (muhtemelen
/// eski) veri, o draftId'ye ait DAHA YENİ bir sunucu satırını sessizce
/// ezebilirdi. Düzeltme: upsert'ten önce sunucudaki satırın `updated_at`'i
/// okunuyor, payload'daki yerel `updatedAt` (bkz.
/// route_editor_controller.dart `_afterMutation`/`_enqueueSyncIfPossible`)
/// ile karşılaştırılıyor — sunucu yerelden DAHA YENİYSE üzerine
/// yazılmıyor, exception fırlatılıyor (`OutboxSyncService.syncPending()`
/// bunu zaten yakalayıp `OutboxRepository.markFailed`'e çeviriyor, ayrı
/// bir bildirim mekanizması gerekmiyor). Bilinen sınırlama: bu sadece
/// "sessiz veri kaybını engeller", asıl kök nedeni (OS yedeklemesinin
/// draftId'yi taşıması) ORTADAN KALDIRMAZ — o düzeltme (native
/// backup-exclusion) native platform koduna dokunan ayrı bir iş, bu
/// görevin kapsamı dışında.
Future<void> _upsertDraftRoute(Map<String, dynamic> payload, Ref ref) async {
  final userId = ref.read(authPortProvider).currentUser?.id;
  if (userId == null) {
    throw StateError('Senkronize edilemedi: oturum yok');
  }

  final client = ref.read(supabaseClientProvider);
  final draftId = payload['draftId'] as String;

  final existingRow = await client
      .from('routes')
      .select('updated_at')
      .eq('id', draftId)
      .maybeSingle();

  if (existingRow != null) {
    final serverUpdatedAt = DateTime.parse(
      existingRow['updated_at'] as String,
    );
    // Eski (bu düzeltmeden önce kuyruklanmış) outbox girdilerinde bu alan
    // yok — payload'ı bilerek eski davranışa (koşulsuz upsert) düşürüyoruz,
    // çünkü aksi halde bu girdiler `markFailed`'e düşüp hiç senkronize
    // OLAMAZDI. Karşılaştırma sadece elimizde GERÇEKTEN iki taraflı veri
    // varken yapılabilir.
    final localUpdatedAtRaw = payload['updatedAt'] as String?;
    if (localUpdatedAtRaw != null) {
      final localUpdatedAt = DateTime.parse(localUpdatedAtRaw);
      if (serverUpdatedAt.isAfter(localUpdatedAt)) {
        throw StateError(
          'Senkronize edilemedi: sunucudaki taslak (id=$draftId) yerel '
          'sürümden daha yeni ($serverUpdatedAt > $localUpdatedAt) — '
          'muhtemelen aynı draftId OS düzeyi yedeklemeyle başka bir '
          'cihaza taşınmış ve orada daha yeni bir yazım oluşmuş. Sessiz '
          'veri kaybını önlemek için üzerine yazılmadı.',
        );
      }
    }
  }

  final waypoints = (payload['waypoints'] as List<dynamic>)
      .cast<Map<String, dynamic>>();
  final points = waypoints.map((w) => '${w['lng']} ${w['lat']} 0').join(', ');
  final wkt = 'SRID=4326;LINESTRING Z($points)';

  await client.from('routes').upsert({
    'id': draftId,
    'creator_id': userId,
    'title': payload['title'],
    'mode': payload['mode'],
    'geom': wkt,
  });
}

/// Uygulama boyunca bağlantı durumunu dinler, bağlantı her geldiğinde
/// (ve açılışta zaten bağlıysa hemen) bekleyen outbox girdilerini
/// senkronize etmeyi dener. `MyApp` bunu bir kez `ref.watch` ederek
/// etkinleştirir — `Provider<void>` değeri hiç değişmediği için bu
/// gereksiz rebuild'e yol açmaz, sadece dinleyiciyi uygulamanın ömrü
/// boyunca canlı tutar.
final outboxAutoSyncProvider = Provider<void>((ref) {
  final connectivity = ref.watch(connectivityPortProvider);
  final syncService = ref.watch(outboxSyncServiceProvider);

  final subscription = connectivity.onConnectivityChanged().listen((
    isConnected,
  ) {
    if (isConnected) unawaited(syncService.syncPending());
  });
  ref.onDispose(subscription.cancel);

  unawaited(
    connectivity.isConnected().then((connected) {
      if (connected) unawaited(syncService.syncPending());
    }),
  );
});
