import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

// `infra/supabase` altında yerel bir Supabase çalışıyor olmalı
// (`supabase start`) — bu testler gerçek `discover_routes` RPC'sini çağırır
// (bkz. `infra/supabase/migrations/0004_discover_routes.sql`), mock değil.
// Draft'ların hiç sızmadığı ve filtrelerin doğru çalıştığı KRİTİK
// doğrulama zaten pgTAP'ta (`infra/supabase/tests/discover_routes_test.sql`)
// — bu test sadece Dart tarafındaki RPC çağrısı/parametre eşlemesi/satır
// map'lemesinin gerçekten çalıştığını kanıtlıyor.
const _url = 'http://127.0.0.1:54321';
const _anonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.'
    'CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';

void main() {
  late SupabaseClient client;
  late SupabaseRoutesAdapter adapter;

  const origin = LatLng(latitude: 41, longitude: 29);

  setUp(() {
    client = SupabaseClient(
      _url,
      _anonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
    adapter = SupabaseRoutesAdapter(client);
  });

  tearDown(() async {
    await client.dispose();
  });

  String uniqueEmail() =>
      'routes-adapter-test-'
      '${DateTime.now().microsecondsSinceEpoch}@example.com';

  Future<String> signUpAndCreateRoute({
    required String title,
    required String mode,
    required List<String> categories,
  }) async {
    final signUpResult = await SupabaseAuthAdapter(
      client,
    ).signUpWithEmail(email: uniqueEmail(), password: 'StrongPass123!');
    final userId = signUpResult.valueOrNull!.id;

    final row = await client
        .from('routes')
        .insert({
          'creator_id': userId,
          'title': title,
          'mode': mode,
          'categories': categories,
          'status': 'published',
          'geom': 'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
        })
        .select()
        .single();
    return row['id'] as String;
  }

  test(
    'discoverRoutes yakındaki yayınlanmış rotayı doğru alanlarla döner',
    () async {
      final routeId = await signUpAndCreateRoute(
        title: 'Adapter testi - doğa yürüyüşü',
        mode: 'walk',
        categories: ['nature'],
      );

      final result = await adapter.discoverRoutes(
        near: origin,
        mode: TravelMode.walk,
      );

      expect(result.isOk, isTrue);
      final match = result.valueOrNull!.firstWhere((r) => r.id == routeId);
      expect(match.title, 'Adapter testi - doğa yürüyüşü');
      expect(match.mode, TravelMode.walk);
      expect(match.categories, [RouteCategory.nature]);
      expect(match.lengthM, greaterThan(0));
      // `before_route_save` trigger'ı yayınlanan rotanın uçlarını 150m
      // budar (gizlilik, bkz. 0003_routes.sql) — bu yüzden `start_point`
      // origin'in TAM üstünde değil, ~150m kadar kayık. Burada test edilen
      // pruning matematiği değil (o zaten pgTAP'ta), adapter'ın
      // `distance_m`'i doğru okuyup taşıdığı — 1km'lik kısa test rotası
      // için makul bir üst sınır yeterli.
      expect(match.distanceM, lessThan(1000));

      await client.from('routes').delete().eq('id', routeId);
    },
  );

  test('discoverRoutes mod filtresine uymayan rotayı hariç tutar', () async {
    final routeId = await signUpAndCreateRoute(
      title: 'Adapter testi - bisiklet',
      mode: 'bike',
      categories: ['culture'],
    );

    final result = await adapter.discoverRoutes(
      near: origin,
      mode: TravelMode.walk,
    );

    expect(result.isOk, isTrue);
    expect(result.valueOrNull!.any((r) => r.id == routeId), isFalse);

    await client.from('routes').delete().eq('id', routeId);
  });

  test(
    'discoverRoutes keyset sayfalama: cursor verilmeden 1. sayfa, '
    "DiscoverRoutesCursor.fromLast ile kurulan cursor'la 2. sayfa — "
    'ikisi birlikte tekrarsız/eksiksiz tüm rotaları kapsar',
    () async {
      final routeIds = [
        await signUpAndCreateRoute(
          title: 'Sayfalama testi 1',
          mode: 'walk',
          categories: ['nature'],
        ),
        await signUpAndCreateRoute(
          title: 'Sayfalama testi 2',
          mode: 'walk',
          categories: ['nature'],
        ),
        await signUpAndCreateRoute(
          title: 'Sayfalama testi 3',
          mode: 'walk',
          categories: ['nature'],
        ),
      ];

      final page1 = await adapter.discoverRoutes(
        near: origin,
        mode: TravelMode.walk,
        limit: 2,
      );
      expect(page1.isOk, isTrue);
      final page1Items = page1.valueOrNull!;
      expect(page1Items.length, 2);

      final page2 = await adapter.discoverRoutes(
        near: origin,
        mode: TravelMode.walk,
        limit: 10,
        cursor: DiscoverRoutesCursor.fromLast(page1Items.last),
      );
      expect(page2.isOk, isTrue);
      final page2Items = page2.valueOrNull!;

      final combinedIds = {
        for (final item in page1Items) item.id,
        for (final item in page2Items) item.id,
      };
      // Sadece bu testin oluşturduğu 3 rotaya bak — origin'e yakın başka
      // testlerin rotaları da olabilir (aynı test dosyasındaki diğer
      // testler kendi verisini kendi temizliyor, ama paralel çalışma
      // riskine karşı sağlam kalsın diye kesişim alınıyor, tüm sonucun
      // TAM 3 olduğu varsayılmıyor).
      for (final id in routeIds) {
        expect(
          combinedIds.contains(id),
          isTrue,
          reason: "sayfa 1 + sayfa 2 birlikte $id'yi kapsamalı",
        );
      }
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

      for (final id in routeIds) {
        await client.from('routes').delete().eq('id', id);
      }
    },
  );

  test(
    'recordRouteView view_count sütununu GERÇEKTEN artırır '
    '(backlog: "hotness\'ın TAM formülü uygulanmadı")',
    () async {
      final routeId = await signUpAndCreateRoute(
        title: 'Görüntülenme testi',
        mode: 'walk',
        categories: ['nature'],
      );

      final result = await adapter.recordRouteView(routeId: routeId);
      expect(result.isOk, isTrue);

      final row = await client
          .from('routes')
          .select('view_count')
          .eq('id', routeId)
          .single();
      expect(row['view_count'], 1);

      await client.from('routes').delete().eq('id', routeId);
    },
  );

  test(
    "addRouteMedia/getRouteMedia/deleteRouteMedia döngüsü — Storage'a "
    'GERÇEKTEN yükler ve siler (Faz 4, Sprint 4.3)',
    () async {
      final routeId = await signUpAndCreateRoute(
        title: 'Medya testi',
        mode: 'walk',
        categories: ['nature'],
      );
      final fakeImageBytes = List<int>.filled(16, 0);

      final addResult = await adapter.addRouteMedia(
        routeId: routeId,
        bytes: fakeImageBytes,
        fileExtension: 'jpg',
      );
      expect(addResult.isOk, isTrue);
      final added = addResult.valueOrNull!;
      expect(added.url, contains(routeId));
      expect(added.sortOrder, 0);

      final listResult = await adapter.getRouteMedia(routeId: routeId);
      expect(listResult.isOk, isTrue);
      expect(listResult.valueOrNull!.map((m) => m.id), contains(added.id));

      final deleteResult = await adapter.deleteRouteMedia(
        mediaId: added.id,
      );
      expect(deleteResult.isOk, isTrue);

      final afterDelete = await adapter.getRouteMedia(routeId: routeId);
      expect(afterDelete.valueOrNull, isEmpty);

      await client.from('routes').delete().eq('id', routeId);
    },
  );

  test(
    'deleteRoute: fotoğraflı bir rotayı GERÇEKTEN siler — hem Storage '
    "nesnesini hem DB satırlarını (Sprint 4.3'ün asıl kabul kriteri: "
    "rota silinince route_media de siliniyor, storage'daki dosyalar da)",
    () async {
      final routeId = await signUpAndCreateRoute(
        title: 'Silinecek rota',
        mode: 'walk',
        categories: ['nature'],
      );
      final addResult = await adapter.addRouteMedia(
        routeId: routeId,
        bytes: List<int>.filled(16, 0),
        fileExtension: 'jpg',
      );
      expect(addResult.isOk, isTrue);
      final storagePath =
          (await client
                  .from('route_media')
                  .select('storage_path')
                  .eq('route_id', routeId)
                  .single())['storage_path']
              as String;

      final deleteResult = await adapter.deleteRoute(routeId: routeId);
      expect(deleteResult.isOk, isTrue);

      final routeRow = await client
          .from('routes')
          .select('id')
          .eq('id', routeId)
          .maybeSingle();
      expect(routeRow, isNull, reason: 'routes satırı GERÇEKTEN silinmeli');

      final mediaRows = await client
          .from('route_media')
          .select('id')
          .eq('route_id', routeId);
      expect(
        mediaRows,
        isEmpty,
        reason: 'route_media satırları cascade ile silinmeli',
      );

      final storageList = await client.storage
          .from('route-media')
          .list(path: routeId);
      expect(
        storageList.map((f) => '$routeId/${f.name}'),
        isNot(contains(storagePath)),
        reason:
            "Storage'daki GERÇEK dosya da silinmeli (cascade'in "
            'KAPSAMADIĞı kısım)',
      );
    },
  );

  test(
    'deleteRoute: BAŞKASININ rotasını silemez — RouteNotFound döner, '
    'rota silinmeden kalır',
    () async {
      final routeId = await signUpAndCreateRoute(
        title: "Bob'un rotası",
        mode: 'walk',
        categories: ['nature'],
      );
      final otherClient = SupabaseClient(
        _url,
        _anonKey,
        authOptions: const AuthClientOptions(
          authFlowType: AuthFlowType.implicit,
        ),
      );
      await SupabaseAuthAdapter(
        otherClient,
      ).signUpWithEmail(email: uniqueEmail(), password: 'StrongPass123!');
      final asOther = SupabaseRoutesAdapter(otherClient);

      final result = await asOther.deleteRoute(routeId: routeId);
      expect(result.isErr, isTrue);
      expect(result.failureOrNull, isA<RouteNotFound>());

      final stillThere = await client
          .from('routes')
          .select('id')
          .eq('id', routeId)
          .maybeSingle();
      expect(stillThere, isNotNull);

      await otherClient.dispose();
      await client.from('routes').delete().eq('id', routeId);
    },
  );
}
