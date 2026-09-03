import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

// `infra/supabase` altında yerel bir Supabase çalışıyor olmalı
// (`supabase start`). RLS'in KRİTİK doğrulaması zaten pgTAP'ta
// (`infra/supabase/tests/ai_draft_moderation_test.sql`) — bu test Dart
// tarafındaki `listAiDrafts`/`moderateAiDraft`'ın gerçek Supabase'e karşı
// doğru çalıştığını kanıtlıyor (`supabase_social_adapter_test.dart`'ın
// `promoteToModerator` deseninin AYNISI).
const _url = 'http://127.0.0.1:54321';
const _anonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.'
    'CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';
const _serviceRoleKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIs'
    'ImV4cCI6MTk4MzgxMjk5Nn0.'
    'EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU';

// `0018_ai_route_draft.sql`'in oluşturduğu, girişi hiç yapılamayacak
// sistem hesabı.
const _aiCreatorId = '00000000-0000-0000-0000-000000000001';

void main() {
  late SupabaseClient adminClient;
  late SupabaseClient userClient;
  late SupabaseRoutesAdapter userAdapter;
  late String userId;

  String uniqueEmail() =>
      'ai-drafts-adapter-test-'
      '${DateTime.now().microsecondsSinceEpoch}@example.com';

  /// Gerçek `ai-route-draft`'ın yaptığının AYNISI — bir POI + AI taslak
  /// rota + `route_ai_pois` bağlantısı, `service_role` ile.
  Future<String> createAiDraft({String title = 'AI taslağı — test'}) async {
    final poiRow = await adminClient
        .from('pois')
        .insert({
          'source': 'osm',
          'osm_type': 'node',
          'osm_id': DateTime.now().microsecondsSinceEpoch,
          'category': 'cafe',
          'name': 'Adapter Test Kafe',
          'location': 'SRID=4326;POINT(32.80 39.80)',
        })
        .select('id')
        .single();

    final routeRow = await adminClient
        .from('routes')
        .insert({
          'creator_id': _aiCreatorId,
          'title': title,
          'mode': 'walk',
          'geom': 'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.801 39.801 0)',
          'status': 'draft',
          'source': 'ai',
        })
        .select('id')
        .single();

    await adminClient.from('route_ai_pois').insert({
      'route_id': routeRow['id'],
      'poi_id': poiRow['id'],
      'visit_order': 0,
    });

    return routeRow['id'] as String;
  }

  setUp(() async {
    adminClient = SupabaseClient(_url, _serviceRoleKey);
    userClient = SupabaseClient(
      _url,
      _anonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
    final signUpResult = await SupabaseAuthAdapter(
      userClient,
    ).signUpWithEmail(email: uniqueEmail(), password: 'StrongPass123!');
    expect(signUpResult.isOk, isTrue);
    userId = signUpResult.valueOrNull!.id;
    userAdapter = SupabaseRoutesAdapter(userClient);
  });

  tearDown(() async {
    await userClient.dispose();
    await adminClient.dispose();
  });

  test(
    'sıradan bir kullanıcı listAiDrafts çağırınca boş liste alır (RLS)',
    () async {
      await createAiDraft();

      final result = await userAdapter.listAiDrafts();

      expect(result.isOk, isTrue);
      expect(result.valueOrNull, isEmpty);
    },
  );

  test(
    'moderatör listAiDrafts çağırınca taslağı DURAKLARIYLA BİRLİKTE alır',
    () async {
      final routeId = await createAiDraft(title: 'AI taslağı — duraklı');
      await adminClient
          .from('profiles')
          .update({'role': 'moderator'})
          .eq('id', userId);

      final result = await userAdapter.listAiDrafts();

      expect(result.isOk, isTrue);
      final match = result.valueOrNull!.firstWhere((d) => d.id == routeId);
      expect(match.title, 'AI taslağı — duraklı');
      expect(match.mode, TravelMode.walk);
      expect(match.stops, hasLength(1));
      expect(match.stops.single.name, 'Adapter Test Kafe');
      expect(match.stops.single.category, 'cafe');
    },
  );

  test(
    'moderateAiDraft(approve: true) rotayı published yapar VE listeden '
    'kaybolur',
    () async {
      final routeId = await createAiDraft();
      await adminClient
          .from('profiles')
          .update({'role': 'moderator'})
          .eq('id', userId);

      final moderateResult = await userAdapter.moderateAiDraft(
        routeId: routeId,
        approve: true,
      );
      expect(moderateResult.isOk, isTrue);

      final row = await adminClient
          .from('routes')
          .select('status')
          .eq('id', routeId)
          .single();
      expect(row['status'], 'published');

      final afterList = await userAdapter.listAiDrafts();
      expect(afterList.valueOrNull!.any((d) => d.id == routeId), isFalse);
    },
  );

  test('moderateAiDraft(approve: false) rotayı removed yapar', () async {
    final routeId = await createAiDraft();
    await adminClient
        .from('profiles')
        .update({'role': 'moderator'})
        .eq('id', userId);

    final moderateResult = await userAdapter.moderateAiDraft(
      routeId: routeId,
      approve: false,
    );
    expect(moderateResult.isOk, isTrue);

    final row = await adminClient
        .from('routes')
        .select('status')
        .eq('id', routeId)
        .single();
    expect(row['status'], 'removed');
  });

  test(
    'sıradan bir kullanıcı moderateAiDraft çağırırsa RLS reddeder (satır '
    'değişmez)',
    () async {
      final routeId = await createAiDraft();

      final result = await userAdapter.moderateAiDraft(
        routeId: routeId,
        approve: true,
      );

      // `update(...).select()` RLS ile 0 satır etkilenince bir Postgrest
      // hatası ATMAZ (bkz. `moderateAiDraft`'ın doc'u), adapter bunu
      // `RouteNotFound` olarak yorumluyor.
      expect(result.isErr, isTrue);
      expect(result.failureOrNull, isA<RouteNotFound>());

      final row = await adminClient
          .from('routes')
          .select('status')
          .eq('id', routeId)
          .single();
      expect(
        row['status'],
        'draft',
        reason: 'yetkisiz istek satırı DEĞİŞTİRMEMELİ',
      );
    },
  );
}
