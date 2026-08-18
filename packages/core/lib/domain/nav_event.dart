import 'package:core/domain/lat_lng.dart';
import 'package:core/domain/route_plan.dart';

/// Aktif bir navigasyon oturumuna dışarıdan (GPS, kullanıcı, reroute
/// servisi) gelen olaylar — `packages/core/lib/logic/nav_reducer.dart`'taki
/// saf `reduce(NavState, NavEvent)` fonksiyonu bunları `NavState`
/// hiyerarşisine (bkz. `nav_state.dart`) indirger.
///
/// Bu hiyerarşi KASITLI OLARAK "gerçekleşti" olaylarından oluşuyor, "yap"
/// komutlarından değil — ör. [RouteRecalculated] rotanın yeniden
/// hesaplandığını bildirir, reroute isteğini TETİKLEMEZ (o istek
/// `NavRerouting` durumunu gözlemleyen bir üst katmanın, ör. gelecek bir
/// sprint'in Riverpod controller'ının işi — `RoutingPort.route` çağrısı bu
/// saf paketin dışında kalır).
sealed class NavEvent {
  const NavEvent();
}

/// Kullanıcı navigasyon başlatmak istedi; rota hesabı (RoutingPort.route)
/// sürüyor, henüz elde bir plan yok. `NavIdle` -> `NavPlanning`.
final class NavRequested extends NavEvent {
  /// [NavRequested] oluşturur.
  const NavRequested();
}

/// Takip edilecek rota hazır — hesaplama (bu saf fonksiyonun DIŞINDA,
/// `RoutingPort` aracılığıyla) zaten tamamlandı, [plan] sonucu taşır.
/// `NavIdle` veya `NavPlanning` -> `NavActive`.
final class StartNav extends NavEvent {
  /// [StartNav] oluşturur.
  const StartNav(this.plan);

  /// Takip edilecek rota.
  final RoutePlan plan;
}

/// Periyodik konum güncellemesi (GPS fix'i) — navigasyon durum makinesinin
/// birincil "kalp atışı". [timestamp] kasıtlı olarak taşınıyor: `reduce`
/// saf bir fonksiyon olduğundan (bkz. dosya başı doc'u) sapma süresini
/// (`NavOffRoute.since`) duvar saatini OKUYARAK değil, ardışık tick'lerin
/// zaman damgaları arasındaki farkı alarak biriktirir.
final class LocationTick extends NavEvent {
  /// [LocationTick] oluşturur.
  const LocationTick(this.location, this.timestamp);

  /// Güncel konum.
  final LatLng location;

  /// Bu konum örneğinin alındığı an.
  final DateTime timestamp;
}

/// Mevcut manevraya ulaşıldığı sinyali — normalde `NavActive` +
/// [LocationTick] işleyicisi bunu mesafe hesabından OTOMATİK türetir (bkz.
/// `nav_reducer.dart`); bu olay, konum tabanlı olmayan bir tetikleyicinin
/// (ör. gelecekteki bir sensör füzyonu modülünün) aynı geçişi manuel olarak
/// zorlayabilmesi için bir dışa açık (override) yol olarak var.
final class ManeuverReached extends NavEvent {
  /// [ManeuverReached] oluşturur.
  const ManeuverReached();
}

/// Planlanan rotadan sapma algılandı — normalde `NavActive` + [LocationTick]
/// işleyicisi bunu, mevcut konumun plan çoklu çizgisine dik mesafesini
/// hesaplayarak (bkz. `packages/core/lib/logic/path_distance.dart`)
/// OTOMATİK türetir; bu olay harici bir sapma dedektörü için aynı dışa açık
/// (override) yol.
final class DeviatedFromPath extends NavEvent {
  /// [DeviatedFromPath] oluşturur.
  const DeviatedFromPath();
}

/// Sapma, yeniden rota hesaplamayı tetikleyecek eşik süresini AŞTI.
/// Normalde `NavOffRoute` + [LocationTick] işleyicisi bunu zaman damgası
/// farklarını biriktirerek OTOMATİK türetir; bu olay (ör. GPS'ten bağımsız
/// bir sapma tespiti yapan gelecekteki bir modülün) aynı geçişi hemen
/// zorlayabilmesi için dışa açık (override) yol.
final class DeviationPersisted extends NavEvent {
  /// [DeviationPersisted] oluşturur.
  const DeviationPersisted();
}

/// Sapma sonrası yeniden hesaplanan rota geldi (`RoutingPort.route`'un
/// başarılı sonucu, bu paketin dışındaki bir çağıran tarafından elde
/// edildi). `NavRerouting` -> yeni bir `NavActive`.
final class RouteRecalculated extends NavEvent {
  /// [RouteRecalculated] oluşturur.
  const RouteRecalculated(this.plan);

  /// Yeni, güncel rota.
  final RoutePlan plan;
}

/// Son varış noktasına ulaşıldığı sinyali — normalde `NavActive` +
/// [LocationTick] işleyicisi, son manevra da geçildiğinde bunu OTOMATİK
/// türetir; bu olay dışa açık (override) yol (ör. testte veya harici bir
/// "yakınsa bitir" sezgiselinde).
final class DestinationReached extends NavEvent {
  /// [DestinationReached] oluşturur.
  const DestinationReached();
}

/// Kullanıcı (veya sistem) navigasyonu iptal etti. Aktif-benzeri her
/// durumdan `NavIdle`'a döner.
final class NavCancelled extends NavEvent {
  /// [NavCancelled] oluşturur.
  const NavCancelled();
}
