import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

// `infra/supabase` altında yerel bir Supabase çalışıyor olmalı
// (`supabase start`) — bu testler gerçek `route_stars`/`route_comments`/
// `reports`/`user_blocks` tablolarına yazar (bkz.
// `infra/supabase/migrations/0005_social_signal.sql`), mock değil. RLS'in
// KRİTİK doğrulaması zaten pgTAP'ta
// (`infra/supabase/tests/social_signal_test.sql`) — bu test Dart tarafındaki
// adapter'ın gerçek Supabase'e karşı doğru çalıştığını kanıtlıyor,
// `SupabaseAuthAdapter` gibi iki farklı kullanıcı arasında.
const _url = 'http://127.0.0.1:54321';
const _anonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.'
    'CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';

void main() {
  late SupabaseClient aliceClient;
  late SupabaseClient bobClient;
  late SocialPort aliceSocial;
  late SocialPort bobSocial;

  String uniqueEmail(String prefix) =>
      '$prefix-social-test-'
      '${DateTime.now().microsecondsSinceEpoch}@example.com';

  Future<SupabaseClient> signedInClient(String email) async {
    final client = SupabaseClient(
      _url,
      _anonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
    final result = await SupabaseAuthAdapter(
      client,
    ).signUpWithEmail(email: email, password: 'StrongPass123!');
    expect(result.isOk, isTrue);
    return client;
  }

  Future<String> createRoute(SupabaseClient client, {String? title}) async {
    final userId = client.auth.currentUser!.id;
    final row = await client
        .from('routes')
        .insert({
          'creator_id': userId,
          'title': title ?? 'Test rotası',
          'mode': 'walk',
          'status': 'published',
          'geom': 'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
        })
        .select()
        .single();
    return row['id'] as String;
  }

  setUp(() async {
    aliceClient = await signedInClient(uniqueEmail('alice'));
    bobClient = await signedInClient(uniqueEmail('bob'));
    aliceSocial = SupabaseSocialAdapter(aliceClient);
    bobSocial = SupabaseSocialAdapter(bobClient);
  });

  tearDown(() async {
    await aliceClient.dispose();
    await bobClient.dispose();
  });

  test('yıldızlama: star/unstar/isRouteStarredByMe döngüsü', () async {
    final bobRouteId = await createRoute(bobClient);

    expect(
      (await aliceSocial.isRouteStarredByMe(routeId: bobRouteId)).valueOrNull,
      isFalse,
    );

    final starResult = await aliceSocial.starRoute(routeId: bobRouteId);
    expect(starResult.isOk, isTrue);
    expect(
      (await aliceSocial.isRouteStarredByMe(routeId: bobRouteId)).valueOrNull,
      isTrue,
    );

    final row = await bobClient
        .from('routes')
        .select('star_count')
        .eq('id', bobRouteId)
        .single();
    expect(row['star_count'], 1);

    final unstarResult = await aliceSocial.unstarRoute(routeId: bobRouteId);
    expect(unstarResult.isOk, isTrue);
    expect(
      (await aliceSocial.isRouteStarredByMe(routeId: bobRouteId)).valueOrNull,
      isFalse,
    );
  });

  test('kendi rotasını yıldızlamak SocialActionNotAllowed döner', () async {
    final aliceRouteId = await createRoute(aliceClient);

    final result = await aliceSocial.starRoute(routeId: aliceRouteId);

    expect(result.isErr, isTrue);
    expect(result.failureOrNull, isA<SocialActionNotAllowed>());
  });

  test('yorumlar: ekle/listele/sil, yazar kullanıcı adıyla döner', () async {
    final bobRouteId = await createRoute(bobClient);

    final addResult = await aliceSocial.addComment(
      routeId: bobRouteId,
      body: 'harika rota!',
    );
    expect(addResult.isOk, isTrue);
    final comment = addResult.valueOrNull!;
    expect(comment.body, 'harika rota!');
    expect(comment.authorId, aliceClient.auth.currentUser!.id);
    expect(comment.authorUsername, isNotNull);

    final listResult = await bobSocial.listComments(routeId: bobRouteId);
    expect(listResult.valueOrNull!.map((c) => c.id), contains(comment.id));

    final deleteResult = await aliceSocial.deleteComment(
      commentId: comment.id,
    );
    expect(deleteResult.isOk, isTrue);

    final afterDelete = await bobSocial.listComments(routeId: bobRouteId);
    expect(
      afterDelete.valueOrNull!.map((c) => c.id),
      isNot(contains(comment.id)),
    );
  });

  test('rapor: reportContent başarıyla kaydedilir', () async {
    final bobRouteId = await createRoute(bobClient);

    final result = await aliceSocial.reportContent(
      targetType: ReportTargetType.route,
      targetId: bobRouteId,
      reason: 'uygunsuz içerik',
    );

    expect(result.isOk, isTrue);
  });

  test(
    "engelleme: blockUser sonrası bob'un rotası discoverRoutes'ta "
    "alice'e görünmüyor, unblockUser sonrası geri görünür",
    () async {
      final bobRouteId = await createRoute(bobClient);
      final aliceRoutes = SupabaseRoutesAdapter(aliceClient);
      const near = LatLng(latitude: 41, longitude: 29);

      final beforeBlock = await aliceRoutes.discoverRoutes(
        near: near,
        limit: 100,
      );
      expect(beforeBlock.valueOrNull!.map((r) => r.id), contains(bobRouteId));

      final blockResult = await aliceSocial.blockUser(
        userId: bobClient.auth.currentUser!.id,
      );
      expect(blockResult.isOk, isTrue);

      final afterBlock = await aliceRoutes.discoverRoutes(
        near: near,
        limit: 100,
      );
      expect(
        afterBlock.valueOrNull!.map((r) => r.id),
        isNot(contains(bobRouteId)),
      );

      final unblockResult = await aliceSocial.unblockUser(
        userId: bobClient.auth.currentUser!.id,
      );
      expect(unblockResult.isOk, isTrue);

      final afterUnblock = await aliceRoutes.discoverRoutes(
        near: near,
        limit: 100,
      );
      expect(
        afterUnblock.valueOrNull!.map((r) => r.id),
        contains(bobRouteId),
      );
    },
  );
}
