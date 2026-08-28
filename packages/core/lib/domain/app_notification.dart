import 'package:meta/meta.dart';

/// Bir bildirimin türü — `notifications.type` sütununun (bkz.
/// `0015_notifications.sql`) domain karşılığı.
enum AppNotificationType {
  /// Biri seni takip etti.
  newFollower,

  /// Rotana yeni bir yorum geldi.
  newComment,
}

/// Kullanıcının bildirim listesindeki (uygulama-içi + push) tek bir kayıt.
///
/// [routeId]/[commentId] SADECE [type] `newComment` olduğunda dolu olur —
/// `newFollower` için `null` (bkz. `notify_new_follower`/`notify_new_comment`
/// trigger'ları, `0015_notifications.sql`). `actorUsername`/`actorAvatarUrl`
/// bilerek NULL olabilir: `actor_id`'nin FK'si `on delete set null` (bir
/// kullanıcı hesabını silerse geçmiş bildirimler ARŞİV olarak kalır, hayalet
/// bir referansla kırılmaz).
@immutable
final class AppNotification {
  /// [AppNotification] oluşturur.
  const AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    required this.isRead,
    this.actorId,
    this.actorUsername,
    this.actorAvatarUrl,
    this.routeId,
    this.commentId,
  });

  /// Bildirim kimliği.
  final String id;

  /// Bildirim türü.
  final AppNotificationType type;

  /// Bildirime sebep olan kullanıcı — hesabı silinmişse `null`.
  final String? actorId;

  /// [actorId]'nin görünen adı — JOIN'den gelir, `actorId` `null` ise de
  /// `null`.
  final String? actorUsername;

  /// [actorId]'nin avatarı.
  final String? actorAvatarUrl;

  /// İlgili rota — sadece `newComment` için dolu.
  final String? routeId;

  /// İlgili yorum — sadece `newComment` için dolu.
  final String? commentId;

  /// Oluşturulma zamanı.
  final DateTime createdAt;

  /// Kullanıcı bu bildirimi okudu mu (`read_at is not null`).
  final bool isRead;
}
