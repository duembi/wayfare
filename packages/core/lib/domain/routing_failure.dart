/// RoutingPort.route başarısız olduğunda dönebilecek hatalar. Sunum
/// katmanı bunu ARB anahtarlarına maplar — ham Valhalla hatası kullanıcıya
/// asla gösterilmez.
sealed class RoutingFailure {
  const RoutingFailure();
}

/// 2'den az waypoint ile rota istendi — Valhalla'ya gitmeden önce yakalanır.
final class InvalidWaypoints extends RoutingFailure {
  /// [InvalidWaypoints] oluşturur.
  const InvalidWaypoints();
}

/// Verilen waypoint'ler arasında (ör. karadan ayrı bir ada, yol ağı
/// olmayan bir bölge) hiçbir rota bulunamadı.
final class NoRouteFound extends RoutingFailure {
  /// [NoRouteFound] oluşturur.
  const NoRouteFound();
}

/// Ağ isteği tamamlanamadı (bağlantı yok, zaman aşımı vb.).
///
/// `RoutingNetworkUnavailable` adı — `AuthFailure`'daki aynı anlama gelen
/// `NetworkUnavailable` ile isim çakışması `domain.dart` barrel'ında
/// `ambiguous_export` hatası veriyordu (gerçek `dart analyze` ile
/// yakalandı); iki ayrı hata hiyerarşisinin aynı kısa adı taşıması zaten
/// çağıran tarafta hangi katmandan geldiği belirsizleştiriyordu.
final class RoutingNetworkUnavailable extends RoutingFailure {
  /// [RoutingNetworkUnavailable] oluşturur.
  const RoutingNetworkUnavailable();
}

/// Yukarıdakilerin hiçbirine uymayan, beklenmeyen bir hata.
final class UnknownRoutingFailure extends RoutingFailure {
  /// [message] — sadece loglama/Sentry için, kullanıcıya gösterilmez.
  const UnknownRoutingFailure(this.message);

  /// Ham hata mesajı (teşhis amaçlı).
  final String message;
}
