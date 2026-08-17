/// `ProfilePort`'un metotları başarısız olduğunda dönebilecek hatalar.
sealed class ProfileFailure {
  const ProfileFailure();
}

/// Ağ isteği tamamlanamadı.
final class ProfileNetworkUnavailable extends ProfileFailure {
  /// [ProfileNetworkUnavailable] oluşturur.
  const ProfileNetworkUnavailable();
}

/// İstenen kullanıcı yok.
final class ProfileNotFound extends ProfileFailure {
  /// [ProfileNotFound] oluşturur.
  const ProfileNotFound();
}

/// Yukarıdakine uymayan, beklenmeyen bir hata.
final class UnknownProfileFailure extends ProfileFailure {
  /// [message] — sadece loglama/Sentry için, kullanıcıya gösterilmez.
  const UnknownProfileFailure(this.message);

  /// Ham hata mesajı (teşhis amaçlı).
  final String message;
}
