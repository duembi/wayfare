/// RoutesPort.discoverRoutes/getRouteDetail başarısız olduğunda
/// dönebilecek hatalar.
/// Sunum katmanı bunu ARB anahtarlarına maplar — ham Supabase/Postgrest
/// hatası kullanıcıya asla gösterilmez.
sealed class RoutesFailure {
  const RoutesFailure();
}

/// Ağ isteği tamamlanamadı (bağlantı yok, zaman aşımı vb.).
///
/// `RoutesNetworkUnavailable` adı — `AuthFailure`/`RoutingFailure`'daki aynı
/// anlama gelen isimlerle çakışmayı önlemek için (bkz.
/// `routing_failure.dart`'ın aynı gerekçeli notu — `domain.dart` barrel'ında
/// `ambiguous_export` hatası veriyordu).
final class RoutesNetworkUnavailable extends RoutesFailure {
  /// [RoutesNetworkUnavailable] oluşturur.
  const RoutesNetworkUnavailable();
}

/// `RoutesPort.getRouteDetail` için istenen rota yok — hiç var olmadığı
/// için ya da RLS nedeniyle (başkasının yayınlanmamış taslağı) erişilemez
/// olduğu için, bu ikisi client'a KASITLI olarak ayırt ettirilmiyor (aksi
/// halde "bu id var ama sana kapalı" bilgisi taslağın varlığını sızdırır).
final class RouteNotFound extends RoutesFailure {
  /// [RouteNotFound] oluşturur.
  const RouteNotFound();
}

/// Yukarıdakine uymayan, beklenmeyen bir hata.
final class UnknownRoutesFailure extends RoutesFailure {
  /// [message] — sadece loglama/Sentry için, kullanıcıya gösterilmez.
  const UnknownRoutesFailure(this.message);

  /// Ham hata mesajı (teşhis amaçlı).
  final String message;
}
