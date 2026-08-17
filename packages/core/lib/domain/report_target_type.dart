/// Raporlanabilen içerik türü. `infra/supabase/migrations/0005_social_signal.sql`'deki
/// `reports.target_type` check kısıtıyla birebir eşleşir.
enum ReportTargetType {
  /// Bir rota.
  route,

  /// Bir yorum.
  comment,

  /// Bir kullanıcı.
  user,
}
