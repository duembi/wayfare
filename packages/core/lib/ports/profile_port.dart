import 'package:core/domain/domain.dart';

/// Kullanıcı profili sorgulama portu (Sprint 2.3) —
/// `packages/adapters`'daki somut implementasyon (bugün Supabase) bunun
/// arkasında değişebilir.
abstract interface class ProfilePort {
  /// Verilen kullanıcının herkese açık profilini döner.
  Future<Result<Profile, ProfileFailure>> getProfile({required String userId});

  /// ÇAĞIRANIN kendi profilinin görünen adını günceller (backlog:
  /// "Profil düzenleme ekranı yok"). RLS `profiles_update_own`
  /// (`0002_profiles.sql`) zaten sadece `auth.uid() = id` olan satırın
  /// güncellenmesine izin veriyor, bu yüzden ayrı bir `userId` parametresi
  /// almıyor — implementasyon her zaman geçerli oturumun kullanıcısını
  /// hedefler.
  Future<Result<void, ProfileFailure>> updateProfile({
    required String displayName,
  });

  /// ÇAĞIRANIN kendi profil fotoğrafını yükler/değiştirir (backlog:
  /// "Avatar yükleme yok") — `avatars` Supabase Storage bucket'ına
  /// `{userId}/avatar.{fileExtension}` yoluna `upsert` ile yazar (bkz.
  /// `0009_avatar_storage.sql`, RLS bu yolu ZATEN çağıranın kendi
  /// kullanıcısına kısıtlıyor), sonra `profiles.avatar_url`'i yeni herkese
  /// açık URL'e günceller. Başarılıysa yeni URL'i döner — çağıran taraf
  /// (`ProfileController`) sunucuya tekrar sormadan yerel state'i bununla
  /// güncelleyebilsin diye.
  Future<Result<String, ProfileFailure>> uploadAvatar({
    required List<int> bytes,
    required String fileExtension,
  });
}
