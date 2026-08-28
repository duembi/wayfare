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
}
