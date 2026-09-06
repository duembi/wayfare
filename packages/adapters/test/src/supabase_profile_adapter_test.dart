import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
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

// `supabase_social_adapter_test.dart`'ın AYNI deseni — ilk moderatörün
// atanması SADECE `service_role` (RLS'i bypass eden) ile mümkün, bkz.
// `0014_moderation.sql`/`0023_moderator_admin_tool.sql`.
const _serviceRoleKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIs'
    'ImV4cCI6MTk4MzgxMjk5Nn0.'
    'EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU';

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

  test(
    "uploadAvatar Storage'a yükler, public URL döner, getProfile bunu "
    'yansıtır (backlog: "Avatar yükleme yok")',
    () async {
      final adapter = SupabaseProfileAdapter(aliceClient);
      final aliceId = aliceClient.auth.currentUser!.id;

      // Gerçek bir görsel olması gerekmiyor — Storage bucket'ı içerik
      // doğrulaması yapmıyor (bkz. `0009_avatar_storage.sql`'in
      // `allowed_mime_types`'ı sadece Content-Type BAŞLIĞINA bakar,
      // içeriği decode etmez), bu yüzden bayt/uzantı eşleşmesi testin
      // kendi kapsamı dışında — sadece upload+update akışının GERÇEKTEN
      // çalıştığı doğrulanıyor.
      final fakeImageBytes = List<int>.filled(16, 0);

      final uploadResult = await adapter.uploadAvatar(
        bytes: fakeImageBytes,
        fileExtension: 'jpg',
      );
      expect(uploadResult.isOk, isTrue);
      final url = uploadResult.valueOrNull!;
      expect(url, contains(aliceId));
      expect(url, contains('avatar.jpg'));

      final getResult = await adapter.getProfile(userId: aliceId);
      expect(getResult.isOk, isTrue);
      expect(getResult.valueOrNull!.avatarUrl, url);
    },
  );

  test(
    'getUserRoutes keyset sayfalama: cursor verilmeden 1. sayfa, '
    "UserRoutesCursor.fromLast ile kurulan cursor'la 2. sayfa — "
    'ikisi birlikte tekrarsız/eksiksiz tüm rotaları kapsar',
    () async {
      await createRoute(bobClient, status: 'published', title: 'Bob 1');
      await createRoute(bobClient, status: 'published', title: 'Bob 2');
      await createRoute(bobClient, status: 'published', title: 'Bob 3');
      final bobId = bobClient.auth.currentUser!.id;
      final asBob = SupabaseRoutesAdapter(bobClient);

      final page1 = await asBob.getUserRoutes(userId: bobId, limit: 2);
      expect(page1.isOk, isTrue);
      final page1Items = page1.valueOrNull!;
      expect(page1Items.length, 2);

      final page2 = await asBob.getUserRoutes(
        userId: bobId,
        limit: 10,
        cursor: UserRoutesCursor.fromLast(page1Items.last),
      );
      expect(page2.isOk, isTrue);
      final page2Items = page2.valueOrNull!;

      final combinedTitles = {
        for (final item in page1Items) item.title,
        for (final item in page2Items) item.title,
      };
      expect(combinedTitles, {'Bob 1', 'Bob 2', 'Bob 3'});
      expect(
        page1Items
            .map((r) => r.id)
            .toSet()
            .intersection(
              page2Items.map((r) => r.id).toSet(),
            ),
        isEmpty,
        reason: 'sayfa 1 ve sayfa 2 arasında tekrar OLMAMALI',
      );
    },
  );

  test(
    'setModerator: bir moderatör başka bir kullanıcıyı GERÇEKTEN '
    'moderatöre yükseltip geri alabiliyor (backlog: "Moderatör atama/ '
    'kaldırma için bir admin aracı yok")',
    () async {
      final aliceId = aliceClient.auth.currentUser!.id;
      final bobId = bobClient.auth.currentUser!.id;
      await promoteToModerator(aliceId);

      final asAlice = SupabaseProfileAdapter(aliceClient);

      final promoteResult = await asAlice.setModerator(
        userId: bobId,
        isModerator: true,
      );
      expect(promoteResult.isOk, isTrue);
      final promoted = await asAlice.getProfile(userId: bobId);
      expect(promoted.valueOrNull!.isModerator, isTrue);

      final demoteResult = await asAlice.setModerator(
        userId: bobId,
        isModerator: false,
      );
      expect(demoteResult.isOk, isTrue);
      final demoted = await asAlice.getProfile(userId: bobId);
      expect(demoted.valueOrNull!.isModerator, isFalse);
    },
  );

  test(
    'setModerator: SIRADAN bir kullanıcı (moderatör DEĞİL) başkasını '
    'moderatöre yükseltemez — RLS sessizce ProfileNotFound döner',
    () async {
      final bobId = bobClient.auth.currentUser!.id;
      final asAlice = SupabaseProfileAdapter(
        aliceClient,
      ); // Alice moderatör DEĞİL.

      final result = await asAlice.setModerator(
        userId: bobId,
        isModerator: true,
      );

      expect(result.isErr, isTrue);
      expect(result.failureOrNull, isA<ProfileNotFound>());
      final bobProfile = await SupabaseProfileAdapter(
        bobClient,
      ).getProfile(userId: bobId);
      expect(bobProfile.valueOrNull!.isModerator, isFalse);
    },
  );
}
