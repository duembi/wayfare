/// `SocialPort`'un metotları başarısız olduğunda dönebilecek hatalar.
/// Sunum katmanı bunu ARB anahtarlarına maplar — ham Postgrest/ağ hatası
/// kullanıcıya asla gösterilmez.
sealed class SocialFailure {
  const SocialFailure();
}

/// Ağ isteği tamamlanamadı (bağlantı yok, zaman aşımı vb.).
final class SocialNetworkUnavailable extends SocialFailure {
  /// [SocialNetworkUnavailable] oluşturur.
  const SocialNetworkUnavailable();
}

/// İzin verilmeyen bir eylem denendi — RLS tarafından reddedildi (ör. kendi
/// rotasını yıldızlamaya çalışmak, kendini engellemeye çalışmak). Ham
/// Postgres hatası yerine bu, kullanıcıya "bu işlem yapılamıyor" gibi genel
/// ama anlamlı bir mesaj göstermeyi sağlar.
final class SocialActionNotAllowed extends SocialFailure {
  /// [SocialActionNotAllowed] oluşturur.
  const SocialActionNotAllowed();
}

/// Yukarıdakilere uymayan, beklenmeyen bir hata.
final class UnknownSocialFailure extends SocialFailure {
  /// [message] — sadece loglama/Sentry için, kullanıcıya gösterilmez.
  const UnknownSocialFailure(this.message);

  /// Ham hata mesajı (teşhis amaçlı).
  final String message;
}
