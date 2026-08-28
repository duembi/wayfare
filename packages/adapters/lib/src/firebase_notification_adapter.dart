import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [NotificationPort]'un Firebase Cloud Messaging + Supabase
/// implementasyonu (Faz 4, Sprint 4.5, ADR-0009).
///
/// `firebase_messaging` importu BİLEREK sadece bu dosyada — ADR-0009'un
/// uygulama kurallarından biri. `push_tokens`/`notifications` tablolarına
/// erişim `SupabaseSocialAdapter`'daki AYNI `.from()` deseniyle,
/// `_guard`/hata eşlemesi de aynı yapı.
final class FirebaseNotificationAdapter implements NotificationPort {
  /// Verilen Supabase istemcisi üzerinden çalışan bir adapter oluşturur.
  /// [messaging] test'te sahte bir `FirebaseMessaging` enjekte etmek için
  /// — verilmezse `FirebaseMessaging.instance`'a SADECE gerçekten bir
  /// FCM metodu çağrıldığında (lazy) erişilir. Bu bilerek: `.instance`
  /// getter'ının kendisi `Firebase.initializeApp()` henüz çalışmamışsa
  /// fırlıyor — `listNotifications`/`markAsRead` gibi Firebase'e HİÇ
  /// dokunmayan, saf Supabase sorgusu olan metotların gerçek local
  /// Supabase'e karşı (Firebase kurulumundan bağımsız) test edilebilmesi
  /// için constructor'da asla dokunulmuyor.
  FirebaseNotificationAdapter(this._client, {FirebaseMessaging? messaging})
    : _injectedMessaging = messaging;

  final SupabaseClient _client;
  FirebaseMessaging? _injectedMessaging;
  StreamSubscription<String>? _tokenRefreshSub;

  FirebaseMessaging get _messaging =>
      _injectedMessaging ??= FirebaseMessaging.instance;

  String get _myUserId => _client.auth.currentUser!.id;

  String get _platform => Platform.isIOS ? 'ios' : 'android';

  @override
  Future<Result<void, NotificationFailure>> registerDevice() {
    return _guard(() async {
      // FCM token'ı zaman zaman kendiliğinden yenilenir (rotasyon) — ilk
      // başarılı kayıtta bir kere dinleyici kur, elle tekrar
      // `registerDevice()` çağırmaya gerek kalmadan arka planda otomatik
      // yansıt.
      _tokenRefreshSub ??= _messaging.onTokenRefresh.listen(_upsertToken);

      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return const Err(NotificationPermissionDenied());
      }

      final token = await _messaging.getToken();
      if (token == null) return const Err(NotificationPermissionDenied());

      await _upsertToken(token);
      return const Ok(null);
    });
  }

  Future<void> _upsertToken(String token) async {
    await _client.from('push_tokens').upsert({
      'user_id': _myUserId,
      'token': token,
      'platform': _platform,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,token');
  }

  @override
  Future<Result<void, NotificationFailure>> deregisterDevice() {
    return _guard(() async {
      final token = await _messaging.getToken();
      if (token == null) return const Ok(null);
      await _client
          .from('push_tokens')
          .delete()
          .eq('user_id', _myUserId)
          .eq('token', token);
      return const Ok(null);
    });
  }

  @override
  Future<Result<List<AppNotification>, NotificationFailure>>
  listNotifications() {
    return _guard(() async {
      final rows = await _client
          .from('notifications')
          .select(
            'id, type, actor_id, route_id, comment_id, created_at, read_at, '
            'profiles!notifications_actor_id_fkey(username, avatar_url)',
          )
          .order('created_at', ascending: false);
      return Ok([for (final row in rows) _toNotification(row)]);
    });
  }

  @override
  Future<Result<void, NotificationFailure>> markAsRead({
    required String notificationId,
  }) {
    return _guard(() async {
      await _client
          .from('notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', notificationId);
      return const Ok(null);
    });
  }

  // [ÖNEMLİ — v1 sınırlaması, bkz. infra/supabase/functions/push/index.ts
  // doc'u] Edge Function hem `notification` (sistem tepsisi, arka
  // planda/kapalıyken OS'un OTOMATİK gösterdiği, ŞU AN sabit Türkçe metin)
  // HEM `data` (bu adapter'ın okuduğu, deep-link alanları) taşıyan bir
  // FCM mesajı gönderiyor — SADECE `data` yeterli OLMAZDI: Android/iOS,
  // uygulama arka plandayken/kapalıyken saf data mesajlarını sistem
  // tepsisinde OTOMATİK göstermez, bu da ADR-0009'un asıl kabul kriterini
  // ("cihaza gerçek bir push düşer") bozardı. `data` anahtarları:
  // notification_id/type/actor_id/route_id/comment_id — notifications
  // tablosunun sütunlarıyla BİREBİR aynı isimler.
  @override
  Stream<AppNotification> get onNotificationTapped =>
      FirebaseMessaging.onMessageOpenedApp.map(_toNotificationFromMessage);

  AppNotification _toNotificationFromMessage(RemoteMessage message) {
    final data = message.data;
    return AppNotification(
      id: data['notification_id'] as String? ?? '',
      type: _typeFromDb(data['type'] as String? ?? 'new_follower'),
      actorId: data['actor_id'] as String?,
      routeId: data['route_id'] as String?,
      commentId: data['comment_id'] as String?,
      // Push payload'ı bu ikisini taşımıyor (deep-link'e gerek yok) —
      // dokunulan bir bildirim zaten "az önce geldi" ve "henüz okunmadı".
      createdAt: DateTime.now(),
      isRead: false,
    );
  }

  AppNotification _toNotification(Map<String, dynamic> row) {
    final actorProfile = row['profiles'] as Map<String, dynamic>?;
    return AppNotification(
      id: row['id'] as String,
      type: _typeFromDb(row['type'] as String),
      actorId: row['actor_id'] as String?,
      actorUsername: actorProfile?['username'] as String?,
      actorAvatarUrl: actorProfile?['avatar_url'] as String?,
      routeId: row['route_id'] as String?,
      commentId: row['comment_id'] as String?,
      createdAt: DateTime.parse(row['created_at'] as String),
      isRead: row['read_at'] != null,
    );
  }

  AppNotificationType _typeFromDb(String value) => switch (value) {
    'new_follower' => AppNotificationType.newFollower,
    'new_comment' => AppNotificationType.newComment,
    _ => throw ArgumentError('Bilinmeyen bildirim türü: $value'),
  };

  Future<Result<T, NotificationFailure>> _guard<T>(
    Future<Result<T, NotificationFailure>> Function() action,
  ) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      return Err(_mapPostgrestException(e));
    } on SocketException {
      return const Err(NotificationNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownNotificationFailure(e.toString()));
    }
  }

  NotificationFailure _mapPostgrestException(PostgrestException e) {
    switch (e.code) {
      case '42501': // insufficient_privilege — RLS reddi
        return const UnknownNotificationFailure('RLS reddi');
      default:
        return UnknownNotificationFailure(e.message);
    }
  }

  /// Adapter artık kullanılmayacaksa çağrılmalı — token yenileme
  /// dinleyicisini kapatır (hiç `registerDevice()` çağrılmadıysa no-op).
  Future<void> dispose() async => _tokenRefreshSub?.cancel();
}
