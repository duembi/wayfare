import 'dart:io';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [RoutesPort]'un Supabase implementasyonu — `discover_routes` RPC'sini
/// çağırır (bkz. `infra/supabase/migrations/0007_discover_routes_keyset.sql`,
/// keyset sayfalamaya geçmeden önceki sürüm `0004_discover_routes.sql`'de).
/// PostgREST'in `.from()` filtre sözdizimi `ST_DWithin` gibi PostGIS
/// fonksiyonlarını desteklemediği için RPC gerekiyor (repodaki ilk
/// `.rpc()` kullanımı).
final class SupabaseRoutesAdapter implements RoutesPort {
  /// Verilen Supabase istemcisi üzerinden çalışan bir adapter oluşturur.
  const SupabaseRoutesAdapter(this._client);

  final SupabaseClient _client;

  @override
  Future<Result<List<RouteSummary>, RoutesFailure>> discoverRoutes({
    required LatLng near,
    TravelMode? mode,
    Set<RouteCategory> categories = const {},
    double radiusM = 15000,
    int limit = 20,
    DiscoverRoutesCursor? cursor,
  }) async {
    try {
      final rows = await _client.rpc<List<dynamic>>(
        'discover_routes',
        params: {
          'p_lng': near.longitude,
          'p_lat': near.latitude,
          if (mode != null) 'p_mode': _modeToDb(mode),
          if (categories.isNotEmpty)
            'p_categories': [
              for (final category in categories) _categoryToDb(category),
            ],
          'p_radius_m': radiusM,
          'p_limit': limit,
          if (cursor != null) ...{
            'p_cursor_score': cursor.score,
            'p_cursor_created_at': cursor.createdAt.toIso8601String(),
            'p_cursor_id': cursor.id,
          },
        },
      );

      return Ok([
        for (final row in rows.cast<Map<String, dynamic>>()) _toSummary(row),
      ]);
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<RouteDetail, RoutesFailure>> getRouteDetail({
    required String routeId,
  }) async {
    try {
      final row = await _client
          .from('routes')
          .select(
            'id, creator_id, title, description, status, categories, mode, '
            'length_m, est_duration_s, elevation_gain_m, star_count, '
            'comment_count, completion_count, created_at, '
            'profiles(username)',
          )
          .eq('id', routeId)
          .maybeSingle();

      // `null` iki durumu da kapsar: id hiç yok, ya da RLS (başkasının
      // taslağı) engelliyor — bkz. RouteNotFound'ın kendi doc'u, bu ikisi
      // KASITLI ayırt edilmiyor.
      if (row == null) return const Err(RouteNotFound());

      return Ok(_toDetail(row));
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<List<RouteListItem>, RoutesFailure>> getUserRoutes({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  }) async {
    try {
      var query = _client
          .from('routes')
          .select(
            'id, title, categories, mode, status, length_m, star_count, '
            'comment_count, created_at',
          )
          .eq('creator_id', userId);

      if (cursor != null) {
        // Keyset filtresi — `order by created_at desc, id desc` ile
        // BİREBİR aynı iki alan. PostgREST'in `.from()` sözdizimi
        // `(created_at, id) < (x, y)` gibi bir SATIR karşılaştırması
        // desteklemediğinden (bkz. `discover_routes`'un RPC olmasının
        // AYNI gerekçesi — burada RPC'ye gerek yok, sadece bileşik filtre
        // PostgREST'in `.or()`'uyla ifade ediliyor), eşdeğeri
        // `created_at < x OR (created_at = x AND id < y)` olarak yazılır.
        final cursorIso = cursor.createdAt.toIso8601String();
        query = query.or(
          'created_at.lt.$cursorIso,'
          'and(created_at.eq.$cursorIso,id.lt.${cursor.id})',
        );
      }

      final rows = await query
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .limit(limit);

      return Ok([for (final row in rows) _toListItem(row)]);
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<void, RoutesFailure>> recordRouteView({
    required String routeId,
  }) async {
    try {
      await _client.rpc<void>(
        'increment_route_view',
        params: {'p_route_id': routeId},
      );
      return const Ok(null);
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<List<RouteSummary>, RoutesFailure>> getFollowingFeed({
    required LatLng near,
    int limit = 20,
    UserRoutesCursor? cursor,
  }) async {
    try {
      final rows = await _client.rpc<List<dynamic>>(
        'get_following_feed',
        params: {
          'p_lng': near.longitude,
          'p_lat': near.latitude,
          'p_limit': limit,
          if (cursor != null) ...{
            'p_cursor_created_at': cursor.createdAt.toIso8601String(),
            'p_cursor_id': cursor.id,
          },
        },
      );

      return Ok([
        for (final row in rows.cast<Map<String, dynamic>>())
          _toFeedSummary(row),
      ]);
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  /// `get_following_feed`'in satırını `_toSummary`'den AYRI bir mapper'a
  /// ihtiyaç var çünkü RPC `final_score` sütunu DÖNMÜYOR (feed
  /// kişiselleştirme sıralaması kullanmıyor, bkz. `RoutesPort.
  /// getFollowingFeed`'in doc'u) — [RouteSummary.finalScore] yine de
  /// dolu olmalı (non-nullable), bu yüzden [RouteSummary.hotness] ile
  /// AYNI değere set ediliyor; hiçbir çağıran bunu okumuyor (feed
  /// sayfalaması `UserRoutesCursor`'ın created_at/id'sini kullanıyor).
  RouteSummary _toFeedSummary(Map<String, dynamic> row) {
    final hotness = (row['hotness'] as num).toDouble();
    return RouteSummary(
      id: row['id'] as String,
      title: row['title'] as String,
      categories: [
        for (final value in (row['categories'] as List<dynamic>).cast<String>())
          _categoryFromDb(value),
      ],
      mode: _modeFromDb(row['mode'] as String),
      lengthM: (row['length_m'] as num).toDouble(),
      estDurationS: (row['est_duration_s'] as num?)?.toInt(),
      elevationGainM: (row['elevation_gain_m'] as num?)?.toDouble(),
      starCount: row['star_count'] as int,
      commentCount: row['comment_count'] as int,
      completionCount: row['completion_count'] as int,
      distanceM: (row['distance_m'] as num).toDouble(),
      previewGeoJson: row['preview_geojson'] as String,
      hotness: hotness,
      finalScore: hotness,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }

  RouteListItem _toListItem(Map<String, dynamic> row) {
    return RouteListItem(
      id: row['id'] as String,
      title: row['title'] as String,
      categories: [
        for (final value in (row['categories'] as List<dynamic>).cast<String>())
          _categoryFromDb(value),
      ],
      mode: _modeFromDb(row['mode'] as String),
      status: _statusFromDb(row['status'] as String),
      lengthM: (row['length_m'] as num).toDouble(),
      starCount: row['star_count'] as int,
      commentCount: row['comment_count'] as int,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }

  RouteStatus _statusFromDb(String value) => switch (value) {
    'draft' => RouteStatus.draft,
    'published' => RouteStatus.published,
    'flagged' => RouteStatus.flagged,
    'removed' => RouteStatus.removed,
    _ => throw ArgumentError('Bilinmeyen routes.status: $value'),
  };

  RouteDetail _toDetail(Map<String, dynamic> row) {
    final creatorProfile = row['profiles'] as Map<String, dynamic>?;
    return RouteDetail(
      id: row['id'] as String,
      creatorId: row['creator_id'] as String,
      creatorUsername: creatorProfile?['username'] as String?,
      title: row['title'] as String,
      description: row['description'] as String?,
      status: _statusFromDb(row['status'] as String),
      categories: [
        for (final value in (row['categories'] as List<dynamic>).cast<String>())
          _categoryFromDb(value),
      ],
      mode: _modeFromDb(row['mode'] as String),
      lengthM: (row['length_m'] as num).toDouble(),
      estDurationS: (row['est_duration_s'] as num?)?.toInt(),
      elevationGainM: (row['elevation_gain_m'] as num?)?.toDouble(),
      starCount: row['star_count'] as int,
      commentCount: row['comment_count'] as int,
      completionCount: row['completion_count'] as int,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }

  RouteSummary _toSummary(Map<String, dynamic> row) {
    return RouteSummary(
      id: row['id'] as String,
      title: row['title'] as String,
      categories: [
        for (final value in (row['categories'] as List<dynamic>).cast<String>())
          _categoryFromDb(value),
      ],
      mode: _modeFromDb(row['mode'] as String),
      lengthM: (row['length_m'] as num).toDouble(),
      estDurationS: (row['est_duration_s'] as num?)?.toInt(),
      elevationGainM: (row['elevation_gain_m'] as num?)?.toDouble(),
      starCount: row['star_count'] as int,
      commentCount: row['comment_count'] as int,
      completionCount: row['completion_count'] as int,
      distanceM: (row['distance_m'] as num).toDouble(),
      previewGeoJson: row['preview_geojson'] as String,
      hotness: (row['hotness'] as num).toDouble(),
      finalScore: (row['final_score'] as num).toDouble(),
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }

  String _modeToDb(TravelMode mode) => switch (mode) {
    TravelMode.walk => 'walk',
    TravelMode.bike => 'bike',
    TravelMode.scooter => 'scooter',
  };

  TravelMode _modeFromDb(String value) => switch (value) {
    'walk' => TravelMode.walk,
    'bike' => TravelMode.bike,
    'scooter' => TravelMode.scooter,
    _ => throw ArgumentError('Bilinmeyen travel_mode: $value'),
  };

  String _categoryToDb(RouteCategory category) => category.name;

  RouteCategory _categoryFromDb(String value) =>
      RouteCategory.values.firstWhere(
        (category) => category.name == value,
        orElse: () => throw ArgumentError('Bilinmeyen route_category: $value'),
      );

  @override
  Future<Result<List<RouteMedia>, RoutesFailure>> getRouteMedia({
    required String routeId,
  }) async {
    try {
      final rows = await _client
          .from('route_media')
          .select('id, storage_path, sort_order')
          .eq('route_id', routeId)
          .order('sort_order');

      return Ok([for (final row in rows) _toRouteMedia(row)]);
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<RouteMedia, RoutesFailure>> addRouteMedia({
    required String routeId,
    required List<int> bytes,
    required String fileExtension,
  }) async {
    try {
      // Avatar yüklemenin (`SupabaseProfileAdapter.uploadAvatar`) AKSİNE
      // bir rotanın BİRDEN FAZLA fotoğrafı olabileceğinden sabit bir
      // dosya adı (upsert) yerine benzersiz bir ad gerekiyor —
      // `microsecondsSinceEpoch` yeni bir bağımlılık (ör. `uuid`) EKLEMEDEN
      // pratik bir benzersizlik sağlıyor (bir kullanıcının aynı mikro-
      // saniyede iki fotoğraf yüklemesi gerçekçi değil).
      final fileName =
          '${DateTime.now().microsecondsSinceEpoch}.$fileExtension';
      final path = '$routeId/$fileName';
      await _client.storage
          .from('route-media')
          .uploadBinary(
            path,
            Uint8List.fromList(bytes),
            fileOptions: FileOptions(
              contentType: _contentTypeFor(fileExtension),
            ),
          );

      final existingCount = await _client
          .from('route_media')
          .count()
          .eq('route_id', routeId);
      final row = await _client
          .from('route_media')
          .insert({
            'route_id': routeId,
            'storage_path': path,
            'sort_order': existingCount,
          })
          .select('id, storage_path, sort_order')
          .single();

      return Ok(_toRouteMedia(row));
    } on StorageException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<void, RoutesFailure>> deleteRouteMedia({
    required String mediaId,
  }) async {
    try {
      // Storage'daki GERÇEK dosyayı silmek için önce yolunu öğrenmemiz
      // gerekiyor — `route_media_select_visible` RLS'i sahibin kendi
      // (taslak dahil) medyasını görmesine zaten izin veriyor.
      final row = await _client
          .from('route_media')
          .select('storage_path')
          .eq('id', mediaId)
          .maybeSingle();
      if (row == null) return const Err(UnknownRoutesFailure('bulunamadı'));

      // Sıra ÖNEMLİ (bkz. `RoutesPort.deleteRouteMedia`'nın doc'u): önce
      // Storage, sonra DB satırı. `route_media_storage_delete_own` RLS'i
      // (0013_route_media.sql) bu isteği zaten sahiplik kontrolüyle
      // kısıtlıyor — DB satırını silme yetkisi olmayan biri buraya hiç
      // ulaşamaz.
      await _client.storage.from('route-media').remove([
        row['storage_path'] as String,
      ]);
      await _client.from('route_media').delete().eq('id', mediaId);

      return const Ok(null);
    } on StorageException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<void, RoutesFailure>> deleteRoute({
    required String routeId,
  }) async {
    try {
      // Sıra ÖNEMLİ (`deleteRouteMedia`'nın AYNI dersi): önce Storage'daki
      // GERÇEK dosyalar, sonra rota satırı (`route_media` DB satırları
      // `on delete cascade` ile otomatik gider, ama Storage nesneleri
      // CASCADE'İN KAPSAMI DIŞINDA). `route_media_select_visible` RLS'i
      // sahibin kendi (taslak dahil) medyasını görmesine zaten izin
      // veriyor.
      final mediaRows = await _client
          .from('route_media')
          .select('storage_path')
          .eq('route_id', routeId);

      final paths = [
        for (final row in mediaRows) row['storage_path'] as String,
      ];
      if (paths.isNotEmpty) {
        await _client.storage.from('route-media').remove(paths);
      }

      // `routes` > `for delete using (creator_id = auth.uid())`
      // (`0003_routes.sql`) — başkasının rotasıysa RLS bu DELETE'i
      // sessizce SIFIR satır etkiler (hata FIRLATMAZ), bu yüzden
      // etkilenen satır sayısını KONTROL ediyoruz
      // (`moderateAiDraft`/`publishRoute`'un AYNI deseni).
      final deleted = await _client
          .from('routes')
          .delete()
          .eq('id', routeId)
          .select('id');

      if (deleted.isEmpty) {
        return const Err(RouteNotFound());
      }
      return const Ok(null);
    } on StorageException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<List<AiDraftRoute>, RoutesFailure>> listAiDrafts() async {
    try {
      // `routes_select_ai_draft_moderator` (0021_ai_draft_moderation.sql)
      // zaten SADECE moderatöre görünür satırları döndürür — moderatör
      // DEĞİLSE bu sorgu boş liste verir (bir HATA değil), RLS'in
      // kendisi filtre görevi görüyor, burada ayrı bir `.eq('source',
      // 'ai')` YETERLİ değil (status='draft' de şart, ama zaten RLS
      // bunu garanti ediyor — açıklık için burada da tekrarlanıyor).
      final rows = await _client
          .from('routes')
          .select('id, title, description, mode, created_at')
          .eq('source', 'ai')
          .eq('status', 'draft')
          .order('created_at');

      final drafts = <AiDraftRoute>[];
      for (final row in rows.cast<Map<String, dynamic>>()) {
        final stopsRows = await _client
            .from('route_ai_pois')
            .select('visit_order, pois(name, category)')
            .eq('route_id', row['id'] as String)
            .order('visit_order');

        drafts.add(
          AiDraftRoute(
            id: row['id'] as String,
            title: row['title'] as String,
            description: row['description'] as String?,
            mode: _modeFromDb(row['mode'] as String),
            createdAt: DateTime.parse(row['created_at'] as String),
            stops: [
              for (final stopRow in stopsRows.cast<Map<String, dynamic>>())
                AiDraftStop(
                  name:
                      (stopRow['pois'] as Map<String, dynamic>?)?['name']
                          as String?,
                  category:
                      (stopRow['pois'] as Map<String, dynamic>?)?['category']
                          as String? ??
                      '?',
                  visitOrder: stopRow['visit_order'] as int,
                ),
            ],
          ),
        );
      }

      return Ok(drafts);
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<void, RoutesFailure>> moderateAiDraft({
    required String routeId,
    required bool approve,
  }) async {
    try {
      // `routes_update_ai_draft_moderator`'ın `with check`'i status'u
      // SADECE bu ikisine izin veriyor — moderatör DEĞİLSE ya da satır
      // artık 'draft' değilse RLS bu UPDATE'i sessizce SIFIR satır
      // etkiler (Postgres RLS'in kendi davranışı — hata FIRLATMAZ), bu
      // yüzden etkilenen satır sayısını KONTROL ediyoruz.
      final updated = await _client
          .from('routes')
          .update({'status': approve ? 'published' : 'removed'})
          .eq('id', routeId)
          .select('id');

      if (updated.isEmpty) {
        return const Err(RouteNotFound());
      }
      return const Ok(null);
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  @override
  Future<Result<void, RoutesFailure>> publishRoute({
    required String routeId,
  }) async {
    try {
      // `routes_update_own`'un `with check`'i SADECE `creator_id =
      // auth.uid()` arıyor (moderatör politikasının aksine status'u
      // KISITLAMIYOR) — başkasının rotasıysa RLS bu UPDATE'i sessizce
      // SIFIR satır etkiler (hata FIRLATMAZ), bu yüzden etkilenen satır
      // sayısını KONTROL ediyoruz (moderateAiDraft'ın AYNI deseni).
      final updated = await _client
          .from('routes')
          .update({'status': 'published'})
          .eq('id', routeId)
          .select('id');

      if (updated.isEmpty) {
        return const Err(RouteNotFound());
      }
      return const Ok(null);
    } on PostgrestException catch (e) {
      return Err(UnknownRoutesFailure(e.message));
    } on SocketException {
      return const Err(RoutesNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownRoutesFailure(e.toString()));
    }
  }

  RouteMedia _toRouteMedia(Map<String, dynamic> row) {
    final path = row['storage_path'] as String;
    return RouteMedia(
      id: row['id'] as String,
      url: _client.storage.from('route-media').getPublicUrl(path),
      sortOrder: row['sort_order'] as int,
    );
  }

  String _contentTypeFor(String fileExtension) => switch (fileExtension) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };
}
