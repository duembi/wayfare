/// `NotificationPort`'un metotları başarısız olduğunda dönebilecek hatalar.
sealed class NotificationFailure {
  const NotificationFailure();
}

/// Ağ isteği tamamlanamadı.
final class NotificationNetworkUnavailable extends NotificationFailure {
  /// [NotificationNetworkUnavailable] oluşturur.
  const NotificationNetworkUnavailable();
}

/// Cihaz push izni reddedildi — token hiç üretilemedi. Sunum katmanı bunu
/// "bildirimleri aç" gibi bir CTA'ya maplayabilir; bu bir HATA değil,
/// meşru bir kullanıcı tercihi.
final class NotificationPermissionDenied extends NotificationFailure {
  /// [NotificationPermissionDenied] oluşturur.
  const NotificationPermissionDenied();
}

/// Yukarıdakilere uymayan, beklenmeyen bir hata.
final class UnknownNotificationFailure extends NotificationFailure {
  /// [message] — sadece loglama/Sentry için, kullanıcıya gösterilmez.
  const UnknownNotificationFailure(this.message);

  /// Ham hata mesajı (teşhis amaçlı).
  final String message;
}
