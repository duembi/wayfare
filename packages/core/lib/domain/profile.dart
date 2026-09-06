import 'package:meta/meta.dart';

/// Bir kullanıcının herkese açık profili (Sprint 2.3) — `profiles`
/// tablosunun (bkz. `0002_profiles.sql`) domain karşılığı.
@immutable
final class Profile {
  /// [Profile] oluşturur.
  const Profile({
    required this.id,
    required this.username,
    required this.displayName,
    required this.avatarUrl,
    required this.followerCount,
    required this.followingCount,
    required this.isModerator,
  });

  /// Kullanıcı kimliği (aynı zamanda `auth.users.id`).
  final String id;

  /// Benzersiz kullanıcı adı.
  final String username;

  /// Görünen ad — girilmediyse `null`.
  final String? displayName;

  /// Profil fotoğrafı URL'i — hiç yüklenmediyse `null`. `ProfilePort.
  /// uploadAvatar` ile Supabase Storage'a yüklenir (bkz.
  /// `0009_avatar_storage.sql`); rota fotoğrafı/videosu için AYRI, daha
  /// geniş bir Storage entegrasyonu hâlâ Faz 4'te (bkz.
  /// docs/01_MIMARI_VE_TEKNOLOJI.md Faz 4).
  final String? avatarUrl;

  /// Takipçi sayısı (denormalize — bkz. `bump_follow_counts()`,
  /// `0010_follows.sql`). Faz 4, Sprint 4.1.
  final int followerCount;

  /// Takip edilen kullanıcı sayısı (denormalize, AYNI trigger).
  final int followingCount;

  /// `profiles.role == 'moderator'` (bkz. `0014_moderation.sql`) —
  /// Emre'nin kararıyla ayrı bir `moderators` tablosu yerine tek bir
  /// rol sütunu. UI'da SADECE moderasyon kuyruğu giriş noktasını
  /// göstermek/gizlemek için kullanılır — GERÇEK yetki kontrolü her
  /// zaman sunucu tarafında RLS ile yapılıyor (bkz.
  /// `reports_select_moderator`/`reports_update_moderator`), bu alan
  /// istemci tarafında bir bypass değil.
  final bool isModerator;

  /// Alanları seçici olarak değiştiren bir kopya döner —
  /// `ProfileController`'ın sunucuya tekrar sormadan yerel state'i
  /// güncellediği yerlerde (görünen ad/avatar/takip sayacı) her seferinde
  /// TÜM alanları elle kopyalamak yerine kullanılır. `avatarUrl`'i `null`
  /// YAPMAK gerekmiyor (bir yükleme her zaman yeni bir URL DÖNER, hiç
  /// `null`'a dönmüyor) — bu yüzden `DiscoveryState.copyWith`'teki
  /// `clearX` bayrağı deseni burada gereksiz.
  Profile copyWith({
    String? displayName,
    String? avatarUrl,
    int? followerCount,
    int? followingCount,
    bool? isModerator,
  }) => Profile(
    id: id,
    username: username,
    displayName: displayName ?? this.displayName,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    followerCount: followerCount ?? this.followerCount,
    followingCount: followingCount ?? this.followingCount,
    isModerator: isModerator ?? this.isModerator,
  );
}
