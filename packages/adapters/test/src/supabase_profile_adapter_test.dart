import 'package:adapters/adapters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

// `infra/supabase` altında yerel bir Supabase çalışıyor olmalı
// (`supabase start`) — bu testler gerçek `profiles`/`routes` tablolarına
// karşı çalışır, mock değil. Asıl KRİTİK doğrulama (RLS'in taslak
// görünürlüğünü doğru yönetmesi) zaten `routes_rls_test.sql`'de — bu test
// Dart tarafındaki `getUserRoutes`'un aynı RLS davranışını (kendi
// profilinde taslak dahil, başkasının profilinde sadece yayınlanmış) gerçek
// bir sorguyla doğru yansıttığını kanıtlıyor.
const _url = 'http://127.0.0.1:54321';
const _anonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.'
    'CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';

void main() {
  late SupabaseClient aliceClient;
  late SupabaseClient bobClient;

  String uniqueEmail(String prefix) =>
      '$prefix-profile-test-'
      '${DateTime.now().microsecondsSinceEpoch}@example.com';

  Future<SupabaseClient> signedInClient(String email) async {
    final client = SupabaseClient(
      _url,
      _anonKey,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
    final result = await SupabaseAuthAdapter(
      client,
    ).signUpWithEmail(email: email, password: 'StrongPass123!');
    expect(result.isOk, isTrue);
    return client;
  }

  Future<void> createRoute(
    SupabaseClient client, {
    required String status,
    required String title,
  }) async {
    final userId = client.auth.currentUser!.id;
    await client.from('routes').insert({
      'creator_id': userId,
      'title': title,
      'mode': 'walk',
      'status': status,
      'geom': 'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    });
  }

  setUp(() async {
    aliceClient = await signedInClient(uniqueEmail('alice'));
    bobClient = await signedInClient(uniqueEmail('bob'));
  });

  tearDown(() async {
    await aliceClient.dispose();
    await bobClient.dispose();
  });

  test('getProfile kullanıcı adını/görünen adını doğru döner', () async {
    final adapter = SupabaseProfileAdapter(aliceClient);
    final aliceId = aliceClient.auth.currentUser!.id;

    final result = await adapter.getProfile(userId: aliceId);

    expect(result.isOk, isTrue);
    expect(result.valueOrNull!.id, aliceId);
    expect(result.valueOrNull!.username, isNotEmpty);
  });

  test('updateProfile görünen adı günceller, getProfile bunu yansıtır '
      '(backlog: "Profil düzenleme ekranı yok")', () async {
    final adapter = SupabaseProfileAdapter(aliceClient);
    final aliceId = aliceClient.auth.currentUser!.id;

    final updateResult = await adapter.updateProfile(
      displayName: 'Alice Güncellendi',
    );
    expect(updateResult.isOk, isTrue);

    final getResult = await adapter.getProfile(userId: aliceId);
    expect(getResult.isOk, isTrue);
    expect(getResult.valueOrNull!.displayName, 'Alice Güncellendi');
  });

  test('getUserRoutes: kendi profilinde taslak DAHİL, başkasının '
      'profilinde sadece yayınlanmış görünür', () async {
    await createRoute(bobClient, status: 'published', title: 'Bob yayınlanmış');
    await createRoute(bobClient, status: 'draft', title: 'Bob taslak');
    final bobId = bobClient.auth.currentUser!.id;

    final asBob = SupabaseRoutesAdapter(bobClient);
    final ownProfileRoutes = await asBob.getUserRoutes(userId: bobId);
    expect(ownProfileRoutes.isOk, isTrue);
    expect(
      ownProfileRoutes.valueOrNull!.map((r) => r.title),
      containsAll(['Bob yayınlanmış', 'Bob taslak']),
    );

    final asAlice = SupabaseRoutesAdapter(aliceClient);
    final othersProfileRoutes = await asAlice.getUserRoutes(userId: bobId);
    expect(othersProfileRoutes.isOk, isTrue);
    expect(
      othersProfileRoutes.valueOrNull!.map((r) => r.title),
      contains('Bob yayınlanmış'),
    );
    expect(
      othersProfileRoutes.valueOrNull!.map((r) => r.title),
      isNot(contains('Bob taslak')),
    );
  });
}
