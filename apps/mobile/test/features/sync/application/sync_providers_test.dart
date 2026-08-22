import 'dart:io';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/sync/application/sync_providers.dart';
import 'package:routes/features/sync/data/app_database.dart';
import 'package:routes/features/sync/data/outbox_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

// `infra/supabase` altında yerel bir Supabase çalışıyor olmalı — bu testler
// gerçek HTTP çağrıları yapar, mock değil. 'upsert_draft_route' handler'ının
// EWKT geometri metnini gerçekten kabul ettirdiğini (Sprint 1.4'te bir
// curl probuyla önce doğrulanan yaklaşımın, ASIL kod yolundan da
// çalıştığını) kanıtlar.
const _url = 'http://127.0.0.1:54321';
const _anonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.'
    'CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';

void main() {
  late SupabaseClient client;
  late AuthPort authPort;
  late Directory tempDir;
  late AppDatabase db;
  late ProviderContainer container;

  String uniqueEmail() =>
      'sync-test-${DateTime.now().microsecondsSinceEpoch}@example.com';

  setUp(() async {
    client = SupabaseClient(
      _url,
      _anonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
    authPort = SupabaseAuthAdapter(client);

    tempDir = await Directory.systemTemp.createTemp('sync_providers_test');
    db = AppDatabase(
      NativeDatabase.createInBackground(
        File(p.join(tempDir.path, 'test.sqlite')),
      ),
    );

    container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(client),
        authPortProvider.overrideWithValue(authPort),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);
  });

  tearDown(() async {
    await client.dispose();
    await db.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test(
    "upsert_draft_route handler'ı gerçek sunucuya bir taslak rota yazar",
    () async {
      final signUpResult = await authPort.signUpWithEmail(
        email: uniqueEmail(),
        password: 'StrongPass123!',
      );
      expect(signUpResult.isOk, isTrue);
      final userId = signUpResult.valueOrNull!.id;

      final outboxRepo = OutboxRepository(db);
      const draftId = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';
      await outboxRepo.enqueue(
        id: draftId,
        operationType: 'upsert_draft_route',
        payload: {
          'draftId': draftId,
          'title': 'Sync entegrasyon testi',
          'mode': 'walk',
          'waypoints': [
            {'lat': 40.985, 'lng': 29.023},
            {'lat': 40.99, 'lng': 29.028},
          ],
        },
      );

      await container.read(outboxSyncServiceProvider).syncPending();

      // Girdi başarıyla işlendiyse kuyruktan silinmiş olmalı.
      expect(await outboxRepo.pendingEntries(), isEmpty);

      final row = await client
          .from('routes')
          .select()
          .eq('id', draftId)
          .single();
      expect(row['creator_id'], userId);
      expect(row['title'], 'Sync entegrasyon testi');
      expect(row['mode'], 'walk');
      expect(row['status'], 'draft');
      expect((row['length_m'] as num).toDouble(), greaterThan(0));

      await client.from('routes').delete().eq('id', draftId);
    },
  );

  test(
    'aynı draftId ile ikinci senkron aynı satırı GÜNCELLER, '
    'ikincisini oluşturmaz',
    () async {
      final signUpResult = await authPort.signUpWithEmail(
        email: uniqueEmail(),
        password: 'StrongPass123!',
      );
      final userId = signUpResult.valueOrNull!.id;
      final outboxRepo = OutboxRepository(db);
      const draftId = 'bbbbbbbb-cccc-dddd-eeee-ffffffffffff';

      Future<void> syncWithTitle(String title) async {
        await outboxRepo.enqueue(
          id: draftId,
          operationType: 'upsert_draft_route',
          payload: {
            'draftId': draftId,
            'title': title,
            'mode': 'walk',
            'waypoints': [
              {'lat': 40.985, 'lng': 29.023},
              {'lat': 40.99, 'lng': 29.028},
            ],
          },
        );
        await container.read(outboxSyncServiceProvider).syncPending();
      }

      await syncWithTitle('v1');
      await syncWithTitle('v2 güncellendi');

      final rows = await client
          .from('routes')
          .select()
          .eq('creator_id', userId);
      expect(rows, hasLength(1), reason: 'çift kayıt oluşmamalı');
      expect(rows.single['title'], 'v2 güncellendi');

      await client.from('routes').delete().eq('id', draftId);
    },
  );

  test(
    'sunucu satırı yerelden DAHA YENİYSE upsert reddedilir, sunucu '
    'satırı DEĞİŞMEZ (security-auditor bulgusu, ORTA)',
    () async {
      final signUpResult = await authPort.signUpWithEmail(
        email: uniqueEmail(),
        password: 'StrongPass123!',
      );
      final userId = signUpResult.valueOrNull!.id;
      final outboxRepo = OutboxRepository(db);
      const draftId = 'cccccccc-dddd-eeee-ffff-000000000000';

      // Sunucuda "başka bir cihazdan" gelmiş gibi bir satır oluştur.
      await client.from('routes').insert({
        'id': draftId,
        'creator_id': userId,
        'title': 'Sunucudaki yeni sürüm',
        'mode': 'walk',
        'geom': 'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.01 41.01 0)',
      });
      final serverRowBefore = await client
          .from('routes')
          .select()
          .eq('id', draftId)
          .single();
      final serverUpdatedAt = DateTime.parse(
        serverRowBefore['updated_at'] as String,
      );

      // Yerel taslak, sunucudaki satırdan ÖNCEKİ (eski) bir updatedAt
      // taşıyor — draftId OS yedeklemesiyle taşınmış, bu cihaz hâlâ eski
      // veriyle çalışıyor senaryosunu simüle eder.
      final staleLocalUpdatedAt = serverUpdatedAt.subtract(
        const Duration(minutes: 5),
      );
      await outboxRepo.enqueue(
        id: draftId,
        operationType: 'upsert_draft_route',
        payload: {
          'draftId': draftId,
          'title': 'Eski cihazdaki taslak',
          'mode': 'bike',
          'updatedAt': staleLocalUpdatedAt.toUtc().toIso8601String(),
          'waypoints': [
            {'lat': 40.985, 'lng': 29.023},
            {'lat': 40.99, 'lng': 29.028},
          ],
        },
      );

      await container.read(outboxSyncServiceProvider).syncPending();

      // Girdi sessizce kaybolmamalı — `markFailed`'e düşüp 'failed'
      // durumunda kuyrukta kalmalı (bkz. OutboxSyncService.syncPending,
      // pendingEntries() 'pending' + 'failed' ikisini de döndürür).
      final entries = await outboxRepo.pendingEntries();
      final entry = entries.singleWhere((e) => e.id == draftId);
      expect(entry.status, 'failed');
      expect(entry.lastError, contains('daha yeni'));

      // Asıl kritik doğrulama: sunucudaki satır DEĞİŞMEMİŞ olmalı.
      final serverRowAfter = await client
          .from('routes')
          .select()
          .eq('id', draftId)
          .single();
      expect(serverRowAfter['title'], 'Sunucudaki yeni sürüm');
      expect(serverRowAfter['mode'], 'walk');

      await client.from('routes').delete().eq('id', draftId);
    },
  );

  test(
    'sunucu satırı yerelden ESKİYSE veya HİÇ YOKSA upsert normal '
    'şekilde devam eder (yerel updatedAt payload’da olsa bile)',
    () async {
      await authPort.signUpWithEmail(
        email: uniqueEmail(),
        password: 'StrongPass123!',
      );
      final outboxRepo = OutboxRepository(db);
      const draftId = 'dddddddd-eeee-ffff-0000-111111111111';

      // 1) Sunucuda satır YOK — ilk senkron, updatedAt payload'da olsa
      // bile normal insert olarak devam etmeli.
      await outboxRepo.enqueue(
        id: draftId,
        operationType: 'upsert_draft_route',
        payload: {
          'draftId': draftId,
          'title': 'İlk kayıt',
          'mode': 'walk',
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
          'waypoints': [
            {'lat': 40.985, 'lng': 29.023},
            {'lat': 40.99, 'lng': 29.028},
          ],
        },
      );
      await container.read(outboxSyncServiceProvider).syncPending();

      var row = await client.from('routes').select().eq('id', draftId).single();
      expect(row['title'], 'İlk kayıt');

      // 2) Sunucu satırı VAR ama yerelin updatedAt'i sunucudan DAHA
      // YENİ (normal, tek cihazlık düzenleme akışı) — upsert devam
      // etmeli.
      final serverUpdatedAt = DateTime.parse(row['updated_at'] as String);
      final freshLocalUpdatedAt = serverUpdatedAt.add(
        const Duration(minutes: 1),
      );
      await outboxRepo.enqueue(
        id: draftId,
        operationType: 'upsert_draft_route',
        payload: {
          'draftId': draftId,
          'title': 'İkinci kayıt (aynı cihaz)',
          'mode': 'walk',
          'updatedAt': freshLocalUpdatedAt.toUtc().toIso8601String(),
          'waypoints': [
            {'lat': 40.985, 'lng': 29.023},
            {'lat': 40.99, 'lng': 29.028},
          ],
        },
      );
      await container.read(outboxSyncServiceProvider).syncPending();

      row = await client.from('routes').select().eq('id', draftId).single();
      expect(row['title'], 'İkinci kayıt (aynı cihaz)');

      await client.from('routes').delete().eq('id', draftId);
    },
  );
}
