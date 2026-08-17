import 'package:core/domain/domain.dart';

/// Kullanıcı profili sorgulama portu (Sprint 2.3) —
/// `packages/adapters`'daki somut implementasyon (bugün Supabase) bunun
/// arkasında değişebilir.
// ignore: one_member_abstracts
abstract interface class ProfilePort {
  /// Verilen kullanıcının herkese açık profilini döner.
  Future<Result<Profile, ProfileFailure>> getProfile({
    required String userId,
  });
}
