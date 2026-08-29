import 'dart:io';

import 'package:core/core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [SocialPort]'un Supabase implementasyonu — `route_stars`/
/// `route_comments`/`reports`/`user_blocks` tablolarına doğrudan
/// `.from()` ile konuşur (bkz. `infra/supabase/migrations/0005_social_signal.sql`).
/// RPC gerekmiyor — hiçbiri PostGIS fonksiyonu istemiyor, `RoutesPort`'un
/// aksine.
///
/// Hata eşlemesi (`_mapPostgrestException`) gerçek yerel Supabase'e karşı
/// denenip gözlenen Postgres hata kodlarına dayanıyor: `42501` (RLS
/// reddi — ör. kendi rotasını yıldızlama), `23514` (check kısıtı — ör.
/// kendini engelleme), `23505` (unique ihlali — ör. aynı rotayı iki kez
/// yıldızlama). Üçü de kullanıcıya aynı genel "bu işlem yapılamıyor"
/// mesajıyla gösteriliyor; ham SQLSTATE asla UI'a sızmıyor.
final class SupabaseSocialAdapter implements SocialPort {
  /// Verilen Supabase istemcisi üzerinden çalışan bir adapter oluşturur.
  const SupabaseSocialAdapter(this._client);

  final SupabaseClient _client;

  String get _myUserId => _client.auth.currentUser!.id;

  @override
  Future<Result<bool, SocialFailure>> isRouteStarredByMe({
    required String routeId,
  }) {
    return _guard(() async {
      final row = await _client
          .from('route_stars')
          .select('id')
          .eq('route_id', routeId)
          .eq('user_id', _myUserId)
          .maybeSingle();
      return Ok(row != null);
    });
  }

  @override
  Future<Result<void, SocialFailure>> starRoute({required String routeId}) {
    return _guard(() async {
      await _client.from('route_stars').insert({
        'route_id': routeId,
        'user_id': _myUserId,
      });
      return const Ok(null);
    });
  }

  @override
  Future<Result<void, SocialFailure>> unstarRoute({required String routeId}) {
    return _guard(() async {
      await _client
          .from('route_stars')
          .delete()
          .eq('route_id', routeId)
          .eq('user_id', _myUserId);
      return const Ok(null);
    });
  }

  @override
  Future<Result<List<RouteComment>, SocialFailure>> listComments({
    required String routeId,
  }) {
    return _guard(() async {
      final rows = await _client
          .from('route_comments')
          .select(
            'id, route_id, author_id, body, created_at, updated_at, '
            'profiles(username)',
          )
          .eq('route_id', routeId)
          .order('created_at');
      return Ok([for (final row in rows) _toComment(row)]);
    });
  }

  @override
  Future<Result<RouteComment, SocialFailure>> addComment({
    required String routeId,
    required String body,
  }) {
    return _guard(() async {
      final row = await _client
          .from('route_comments')
          .insert({
            'route_id': routeId,
            'author_id': _myUserId,
            'body': body,
          })
          .select(
            'id, route_id, author_id, body, created_at, updated_at, '
            'profiles(username)',
          )
          .single();
      return Ok(_toComment(row));
    });
  }

  @override
  Future<Result<void, SocialFailure>> deleteComment({
    required String commentId,
  }) {
    return _guard(() async {
      await _client.from('route_comments').delete().eq('id', commentId);
      return const Ok(null);
    });
  }

  @override
  Future<Result<void, SocialFailure>> reportContent({
    required ReportTargetType targetType,
    required String targetId,
    required String reason,
  }) {
    return _guard(() async {
      await _client.from('reports').insert({
        'reporter_id': _myUserId,
        'target_type': targetType.name,
        'target_id': targetId,
        'reason': reason,
      });
      return const Ok(null);
    });
  }

  @override
  Future<Result<void, SocialFailure>> blockUser({required String userId}) {
    return _guard(() async {
      await _client.from('user_blocks').insert({
        'blocker_id': _myUserId,
        'blocked_id': userId,
      });
      return const Ok(null);
    });
  }

  @override
  Future<Result<void, SocialFailure>> unblockUser({required String userId}) {
    return _guard(() async {
      await _client
          .from('user_blocks')
          .delete()
          .eq('blocker_id', _myUserId)
          .eq('blocked_id', userId);
      return const Ok(null);
    });
  }

  @override
  Future<Result<void, SocialFailure>> followUser({required String userId}) {
    return _guard(() async {
      await _client.from('follows').insert({
        'follower_id': _myUserId,
        'followed_id': userId,
      });
      return const Ok(null);
    });
  }

  @override
  Future<Result<void, SocialFailure>> unfollowUser({required String userId}) {
    return _guard(() async {
      await _client
          .from('follows')
          .delete()
          .eq('follower_id', _myUserId)
          .eq('followed_id', userId);
      return const Ok(null);
    });
  }

  @override
  Future<Result<bool, SocialFailure>> isFollowing({required String userId}) {
    return _guard(() async {
      final row = await _client
          .from('follows')
          .select('id')
          .eq('follower_id', _myUserId)
          .eq('followed_id', userId)
          .maybeSingle();
      return Ok(row != null);
    });
  }

  @override
  Future<Result<List<FollowedUser>, SocialFailure>> listFollowers({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  }) {
    return _guard(
      () => _listFollowEdge(
        // `follows.followed_id = userId` olan satırlar — DİĞER taraf
        // (`follower_id`) takipçi profilidir, bu yüzden embed
        // `follows_follower_id_fkey` üzerinden.
        filterColumn: 'followed_id',
        filterValue: userId,
        profileFkey: 'follows_follower_id_fkey',
        limit: limit,
        cursor: cursor,
      ),
    );
  }

  @override
  Future<Result<List<FollowedUser>, SocialFailure>> listFollowing({
    required String userId,
    int limit = 20,
    UserRoutesCursor? cursor,
  }) {
    return _guard(
      () => _listFollowEdge(
        // `listFollowers`'ın AYNI gerekçeli aynası: `follower_id = userId`
        // olan satırlar, DİĞER taraf (`followed_id`) takip edilen profildir.
        filterColumn: 'follower_id',
        filterValue: userId,
        profileFkey: 'follows_followed_id_fkey',
        limit: limit,
        cursor: cursor,
      ),
    );
  }

  /// `listFollowers`/`listFollowing`'in ortak sorgusu — `follows` iki ayrı
  /// FK ile `profiles`'a bağlı olduğundan (`follower_id` VE `followed_id`),
  /// PostgREST'in embed sözdizimi hangi FK'nin kullanılacağını AÇIKÇA
  /// belirtmeyi gerektiriyor (`profiles!<fkey adı>(...)`) — belirtilmezse
  /// "more than one relationship was found" hatası verir (gerçek yerel
  /// Supabase'e karşı canlı doğrulandı). Keyset sayfalama `getUserRoutes`'un
  /// AYNI deseni: `order by created_at desc, id desc`, burada `id` ise
  /// [FollowedUser.followId] — `follows` satırının kendi kimliği, profil
  /// kimliği DEĞİL.
  Future<Result<List<FollowedUser>, SocialFailure>> _listFollowEdge({
    required String filterColumn,
    required String filterValue,
    required String profileFkey,
    required int limit,
    required UserRoutesCursor? cursor,
  }) async {
    var query = _client
        .from('follows')
        .select(
          'id, created_at, '
          'profiles!$profileFkey(id, username, display_name, avatar_url)',
        )
        .eq(filterColumn, filterValue);

    if (cursor != null) {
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

    return Ok([for (final row in rows) _toFollowedUser(row)]);
  }

  FollowedUser _toFollowedUser(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>;
    return FollowedUser(
      userId: profile['id'] as String,
      username: profile['username'] as String,
      displayName: profile['display_name'] as String?,
      avatarUrl: profile['avatar_url'] as String?,
      followId: row['id'] as String,
      followedAt: DateTime.parse(row['created_at'] as String),
    );
  }

  @override
  Future<Result<List<ModeratorReport>, SocialFailure>> listReports() {
    return _guard(() async {
      final rows = await _client
          .from('reports')
          .select(
            'id, target_type, target_id, reason, status, is_overdue, '
            'created_at, profiles(username)',
          )
          .order('is_overdue', ascending: false)
          .order('created_at');

      return Ok([for (final row in rows) _toModeratorReport(row)]);
    });
  }

  @override
  Future<Result<void, SocialFailure>> updateReportStatus({
    required String reportId,
    required ReportStatus status,
  }) {
    return _guard(() async {
      // `reports_update_moderator`'ın USING'i, moderatör OLMAYAN biri
      // için satırı görünmez kılar — bu durumda PostgREST'in kendisi
      // 42501 FIRLATMAZ, sessizce 0 satır günceller (RLS+UPDATE'in
      // bilinen bir tuzağı, `starRoute`/`followUser`'daki INSERT-zamanlı
      // reddin AKSİNE). `.select()` ile GERÇEKTEN kaç satır etkilendiğini
      // görüp 0 ise KENDİMİZ [SocialActionNotAllowed] üretiyoruz.
      final rows = await _client
          .from('reports')
          .update({'status': status.name})
          .eq('id', reportId)
          .select('id');

      if (rows.isEmpty) return const Err(SocialActionNotAllowed());
      return const Ok(null);
    });
  }

  ModeratorReport _toModeratorReport(Map<String, dynamic> row) {
    final reporterProfile = row['profiles'] as Map<String, dynamic>?;
    return ModeratorReport(
      id: row['id'] as String,
      reporterUsername: reporterProfile?['username'] as String?,
      targetType: _targetTypeFromDb(row['target_type'] as String),
      targetId: row['target_id'] as String,
      reason: row['reason'] as String,
      status: _reportStatusFromDb(row['status'] as String),
      isOverdue: row['is_overdue'] as bool,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }

  ReportTargetType _targetTypeFromDb(String value) => switch (value) {
    'route' => ReportTargetType.route,
    'comment' => ReportTargetType.comment,
    'user' => ReportTargetType.user,
    _ => throw ArgumentError('Bilinmeyen report target_type: $value'),
  };

  ReportStatus _reportStatusFromDb(String value) => switch (value) {
    'pending' => ReportStatus.pending,
    'reviewed' => ReportStatus.reviewed,
    'actioned' => ReportStatus.actioned,
    _ => throw ArgumentError('Bilinmeyen report status: $value'),
  };

  RouteComment _toComment(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    final createdAt = DateTime.parse(row['created_at'] as String);
    final updatedAtRaw = row['updated_at'] as String?;
    return RouteComment(
      id: row['id'] as String,
      routeId: row['route_id'] as String,
      authorId: row['author_id'] as String,
      authorUsername: profile?['username'] as String?,
      body: row['body'] as String,
      createdAt: createdAt,
      updatedAt: updatedAtRaw != null
          ? DateTime.parse(updatedAtRaw)
          : createdAt,
    );
  }

  Future<Result<T, SocialFailure>> _guard<T>(
    Future<Result<T, SocialFailure>> Function() action,
  ) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      return Err(_mapPostgrestException(e));
    } on SocketException {
      return const Err(SocialNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownSocialFailure(e.toString()));
    }
  }

  SocialFailure _mapPostgrestException(PostgrestException e) {
    switch (e.code) {
      case '42501': // insufficient_privilege — RLS with check reddi
      case '23514': // check_violation — ör. kendini engelleme
      case '23505': // unique_violation — ör. aynı rotayı iki kez yıldızlama
        return const SocialActionNotAllowed();
      default:
        return UnknownSocialFailure(e.message);
    }
  }
}
