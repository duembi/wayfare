/// Oturum açmış kullanıcının domain temsili. Supabase'in kendi `User`
/// tipini domain katmanına sızdırmamak için var — adapter katmanı bunu üretir.
final class AuthUser {
  /// [AuthUser] oluşturur.
  const AuthUser({required this.id, required this.email, this.displayName});

  /// Supabase `auth.users.id` (uuid).
  final String id;

  /// Kullanıcının e-postası.
  final String email;

  /// Görünen ad; henüz ayarlanmamışsa `null`.
  final String? displayName;
}
