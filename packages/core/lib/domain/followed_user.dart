import 'package:meta/meta.dart';

/// Takipçi/takip edilen listesindeki bir satır (Faz 4, Sprint 4.1 backlog:
/// "Takipçi/takip edilen LİSTESİ ekranı yok") — `SocialPort.listFollowers`/
/// `listFollowing`'in `follows`'u `profiles`'a join'leyip döndürdüğü,
/// listeleme için yeterli minimal profil bilgisi. Tam `Profile` DEĞİL:
/// bu ekran her satır için `follower_count`/`following_count`/
/// `isModerator` gibi alanları göstermiyor, sadece kime dokunulunca
/// hangi profile gidileceğini biliyor.
@immutable
final class FollowedUser {
  /// [FollowedUser] oluşturur.
  const FollowedUser({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.avatarUrl,
    required this.followId,
    required this.followedAt,
  });

  /// Listelenen kullanıcının kimliği — `ProfileScreen`'e gitmek için.
  final String userId;

  /// Benzersiz kullanıcı adı.
  final String username;

  /// Görünen ad — girilmediyse `null`.
  final String? displayName;

  /// Profil fotoğrafı URL'i — hiç yüklenmediyse `null`.
  final String? avatarUrl;

  /// Bu satırı üreten `follows` satırının kendi kimliği — `UserRoutesCursor`
  /// tie-break'i için gerekli (bkz. `UserRoutesCursor.fromFollowedUser`).
  /// [userId] DEĞİL: sıralama `follows.created_at desc, follows.id desc`
  /// üzerinden, `follows` tablosunun kendi satır kimliğine ihtiyaç var.
  final String followId;

  /// İlgili `follows` satırının oluşturulma zamanı — keyset sayfalamanın
  /// birincil sıralama sütunu.
  final DateTime followedAt;
}
