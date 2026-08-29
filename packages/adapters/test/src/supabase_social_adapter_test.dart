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

// Faz 4, Sprint 4.4 — SADECE `_promoteToModerator` yardımcısında
// kullanılır: bir kullanıcıyı moderatöre yükseltmenin GERÇEK yolu artık
// SADECE `service_role` (RLS'i bypass eden) — bkz.
// `0014_moderation.sql`'in "authenticated'ın role sütununu değiştirme
// yetkisi KASITLI olarak yok" notu. Yerel dev sabit demo anahtarı,
// `_anonKey` ile AYNI gerekçeyle (üretimde asla kullanılmaz).
const _serviceRoleKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIs'
    'ImV4cCI6MTk4MzgxMjk5Nn0.'
    'EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU';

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

  /// [userId]'yi `role = 'moderator'` yapar — `service_role` anahtarıyla
  /// AYRI, geçici bir istemci üzerinden (RLS/grant'ı bypass eder, bkz.
  /// dosya başındaki `_serviceRoleKey` doc'u).
  Future<void> promoteToModerator(String userId) async {
    final adminClient = SupabaseClient(_url, _serviceRoleKey);
    await adminClient
        .from('profiles')
        .update({'role': 'moderator'})
        .eq('id', userId);
    await adminClient.dispose();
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

  test(
    'takip: followUser/unfollowUser/isFollowing döngüsü, sayaçlar '
    'GERÇEKTEN güncelleniyor (Faz 4, Sprint 4.1)',
    () async {
      final bobId = bobClient.auth.currentUser!.id;
      final aliceId = aliceClient.auth.currentUser!.id;
      final aliceProfiles = SupabaseProfileAdapter(aliceClient);

      final beforeFollowing = await aliceSocial.isFollowing(userId: bobId);
      expect(beforeFollowing.valueOrNull, isFalse);

      final followResult = await aliceSocial.followUser(userId: bobId);
      expect(followResult.isOk, isTrue);

      final afterFollow = await aliceSocial.isFollowing(userId: bobId);
      expect(afterFollow.valueOrNull, isTrue);

      final bobProfile = await aliceProfiles.getProfile(userId: bobId);
      expect(bobProfile.valueOrNull!.followerCount, 1);
      final aliceProfileAfter = await aliceProfiles.getProfile(
        userId: aliceId,
      );
      expect(aliceProfileAfter.valueOrNull!.followingCount, 1);

      final unfollowResult = await aliceSocial.unfollowUser(userId: bobId);
      expect(unfollowResult.isOk, isTrue);

      final bobProfileAfterUnfollow = await aliceProfiles.getProfile(
        userId: bobId,
      );
      expect(bobProfileAfterUnfollow.valueOrNull!.followerCount, 0);
    },
  );

  test(
    'kendini takip etmeye çalışmak SocialActionNotAllowed döner',
    () async {
      final aliceId = aliceClient.auth.currentUser!.id;
      final result = await aliceSocial.followUser(userId: aliceId);
      expect(result.failureOrNull, isA<SocialActionNotAllowed>());
    },
  );

  test(
    'engelleyen birini takip etmeye çalışmak SocialActionNotAllowed döner',
    () async {
      final aliceId = aliceClient.auth.currentUser!.id;
      final bobId = bobClient.auth.currentUser!.id;

      final blockResult = await bobSocial.blockUser(userId: aliceId);
      expect(blockResult.isOk, isTrue);

      final followResult = await aliceSocial.followUser(userId: bobId);
      expect(followResult.failureOrNull, isA<SocialActionNotAllowed>());
    },
  );

  test(
    'listFollowers/listFollowing: doğru tarafı, doğru profil bilgisiyle '
    'döner (Faz 4, Sprint 4.1 backlog — takipçi/takip edilen listesi)',
    () async {
      final aliceId = aliceClient.auth.currentUser!.id;
      final bobId = bobClient.auth.currentUser!.id;
      final carolClient = await signedInClient(uniqueEmail('carol'));
      final carolId = carolClient.auth.currentUser!.id;
      final carolSocial = SupabaseSocialAdapter(carolClient);

      // alice ve carol, bob'u takip ediyor.
      expect((await aliceSocial.followUser(userId: bobId)).isOk, isTrue);
      expect((await carolSocial.followUser(userId: bobId)).isOk, isTrue);
      // bob, alice'i takip ediyor.
      expect((await bobSocial.followUser(userId: aliceId)).isOk, isTrue);

      final bobFollowers = await aliceSocial.listFollowers(userId: bobId);
      expect(bobFollowers.isOk, isTrue);
      final followerIds = bobFollowers.valueOrNull!
          .map((f) => f.userId)
          .toSet();
      expect(followerIds, {aliceId, carolId});

      final bobFollowing = await aliceSocial.listFollowing(userId: bobId);
      expect(bobFollowing.isOk, isTrue);
      final followingIds = bobFollowing.valueOrNull!
          .map((f) => f.userId)
          .toSet();
      expect(followingIds, {aliceId});

      final aliceFollowerRow = bobFollowers.valueOrNull!.firstWhere(
        (f) => f.userId == aliceId,
      );
      expect(aliceFollowerRow.username, isNotEmpty);

      await carolClient.dispose();
    },
  );

  test(
    'listFollowers sayfalanır — UserRoutesCursor.fromFollowedUser ile '
    'ikinci sayfa ilk sayfayı tekrarlamaz',
    () async {
      final bobId = bobClient.auth.currentUser!.id;
      final followerIds = <String>{};
      for (var i = 0; i < 3; i++) {
        final client = await signedInClient(uniqueEmail('follower$i'));
        final social = SupabaseSocialAdapter(client);
        followerIds.add(client.auth.currentUser!.id);
        expect((await social.followUser(userId: bobId)).isOk, isTrue);
        await client.dispose();
      }

      final firstPage = await aliceSocial.listFollowers(
        userId: bobId,
        limit: 2,
      );
      expect(firstPage.isOk, isTrue);
      expect(firstPage.valueOrNull, hasLength(2));

      final secondPage = await aliceSocial.listFollowers(
        userId: bobId,
        limit: 2,
        cursor: UserRoutesCursor.fromFollowedUser(firstPage.valueOrNull!.last),
      );
      expect(secondPage.isOk, isTrue);
      expect(secondPage.valueOrNull, hasLength(1));

      final allIds = {
        ...firstPage.valueOrNull!.map((f) => f.userId),
        ...secondPage.valueOrNull!.map((f) => f.userId),
      };
      expect(allIds, followerIds);
    },
  );

  test(
    'moderasyon: listReports/updateReportStatus döngüsü, sıradan '
    'kullanıcı durumu GÜNCELLEYEMİYOR (Faz 4, Sprint 4.4)',
    () async {
      final bobId = bobClient.auth.currentUser!.id;
      final bobRouteId = await createRoute(
        bobClient,
        title: 'Moderasyon testi',
      );

      final reportResult = await aliceSocial.reportContent(
        targetType: ReportTargetType.route,
        targetId: bobRouteId,
        reason: 'uygunsuz içerik',
      );
      expect(reportResult.isOk, isTrue);

      await promoteToModerator(bobId);
      final bobList = await bobSocial.listReports();
      expect(bobList.isOk, isTrue);
      final report = bobList.valueOrNull!.firstWhere(
        (r) => r.targetId == bobRouteId,
      );
      expect(report.status, ReportStatus.pending);
      expect(report.isOverdue, isFalse);

      // Alice (raporu açan kendisi DAHİL, moderatör olmadığı sürece)
      // durumu güncelleyemiyor.
      final aliceUpdate = await aliceSocial.updateReportStatus(
        reportId: report.id,
        status: ReportStatus.actioned,
      );
      expect(aliceUpdate.failureOrNull, isA<SocialActionNotAllowed>());

      // Bob (artık moderatör) günceller.
      final bobUpdate = await bobSocial.updateReportStatus(
        reportId: report.id,
        status: ReportStatus.reviewed,
      );
      expect(bobUpdate.isOk, isTrue);

      final afterUpdate = await bobSocial.listReports();
      final updatedReport = afterUpdate.valueOrNull!.firstWhere(
        (r) => r.id == report.id,
      );
      expect(updatedReport.status, ReportStatus.reviewed);
    },
  );
}
