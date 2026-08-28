import 'dart:io';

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
            'id, creator_id, title, description, categories, mode, '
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
}
