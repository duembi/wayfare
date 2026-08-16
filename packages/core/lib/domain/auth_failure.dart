/// Kimlik doğrulama akışında oluşabilecek hatalar. Sunum katmanı bunu ARB
/// anahtarlarına maplar — ham Supabase/sağlayıcı hatası kullanıcıya asla
/// gösterilmez.
sealed class AuthFailure {
  const AuthFailure();
}

/// E-posta/şifre eşleşmedi.
final class InvalidCredentials extends AuthFailure {
  /// [InvalidCredentials] oluşturur.
  const InvalidCredentials();
}

/// Bu e-postayla zaten bir hesap var.
final class EmailAlreadyInUse extends AuthFailure {
  /// [EmailAlreadyInUse] oluşturur.
  const EmailAlreadyInUse();
}

/// Şifre sağlayıcının asgari güvenlik kriterini karşılamıyor.
final class WeakPassword extends AuthFailure {
  /// [WeakPassword] oluşturur.
  const WeakPassword();
}

/// Ağ isteği tamamlanamadı (bağlantı yok, zaman aşımı vb.).
final class NetworkUnavailable extends AuthFailure {
  /// [NetworkUnavailable] oluşturur.
  const NetworkUnavailable();
}

/// Oturum süresi doldu ve sessiz yenileme başarısız oldu — kullanıcı
/// yeniden giriş yapmalı.
final class SessionExpired extends AuthFailure {
  /// [SessionExpired] oluşturur.
  const SessionExpired();
}

/// Google/Apple gibi bir OAuth sağlayıcısı akışı kullanıcı tarafından iptal
/// edildi veya sağlayıcı tarafında başarısız oldu.
final class OAuthFailed extends AuthFailure {
  /// [OAuthFailed] oluşturur.
  const OAuthFailed();
}

/// Yukarıdakilerin hiçbirine uymayan, beklenmeyen bir hata.
final class UnknownAuthFailure extends AuthFailure {
  /// [message] — sadece loglama/Sentry için, kullanıcıya gösterilmez.
  const UnknownAuthFailure(this.message);

  /// Ham hata mesajı (teşhis amaçlı).
  final String message;
}
