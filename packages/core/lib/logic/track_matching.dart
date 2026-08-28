import 'package:core/domain/route_plan.dart';
import 'package:core/domain/track_point.dart';
import 'package:core/logic/geo.dart';
import 'package:core/logic/path_distance.dart';

/// Kaydedilen bir [track]'ın ne kadarının [plan]'ın planlanmış rotasını
/// GERÇEKTEN takip ettiğini hesaplar (Faz 3 "map matching") — 0.0 (hiç
/// rotada değil) ile 1.0 (tamamı rotada) arasında bir oran.
///
/// Her [TrackPoint] için, ZATEN var olan [closestPointOnPath] primitive'i
/// (bkz. `path_distance.dart`) ile `plan.fullPolyline`'a olan dik mesafe
/// hesaplanır; bu mesafe [kOffRoutePedestrianThresholdM]'i AŞMIYORSA nokta
/// "rotada" sayılır — `NavigationController`'ın canlı rota-dışı
/// tespitinde kullandığı AYNI eşik, ayrı bir sabit icat edilmedi
/// (tutarlılık: bir kullanıcı navigasyon sırasında "rota dışı" uyarısı
/// hiç ALMADIYSA, tamamlama özetinde de %100 rotada görmeli).
///
/// **Mesafe ağırlıklı** (nokta-bazlı DEĞİL): iki ardışık `TrackPoint`
/// arasındaki gerçek mesafe ([distanceMeters]), o bacağın İKİ UCU DA
/// rotadaysa "rotada kat edilen mesafe"ye eklenir; sonuç bu toplamın
/// izin toplam uzunluğuna oranıdır. Böylece iki örnek arasında uzun bir
/// sapma boşluğu (ör. GPS örnekleme aralığının seyrekleştiği bir an) artık
/// tek bir nokta kadar hafife alınmıyor, o boşluğun GERÇEK mesafesi kadar
/// ağırlık taşıyor.
///
/// [track] boşsa `0.0` döner (ne "tamamı rotada" ne "hiç rotada değil" —
/// hesaplanacak veri yok, çağıran taraf bunu ayrıca ele almalı, ör.
/// "henüz iz kaydı yok" mesajı). Tek noktalı bir izde (bacak yok) veya
/// izin toplam uzunluğu sıfırsa (ör. kullanıcı tamamen durağan kaldı,
/// tüm örnekler aynı konumda) mesafe ağırlıklandırma anlamsız kaldığından
/// nokta-bazlı orana düşülür.
double onRouteFraction(RoutePlan plan, List<TrackPoint> track) {
  if (track.isEmpty) return 0;

  final polyline = plan.fullPolyline;
  bool isOnRoute(TrackPoint point) =>
      closestPointOnPath(point.location, polyline).distanceM <=
      kOffRoutePedestrianThresholdM;

  final onRouteFlags = [for (final point in track) isOnRoute(point)];

  if (track.length == 1) {
    return onRouteFlags.single ? 1 : 0;
  }

  var onRouteDistanceM = 0.0;
  var totalDistanceM = 0.0;
  for (var i = 0; i < track.length - 1; i++) {
    final legM = distanceMeters(track[i].location, track[i + 1].location);
    totalDistanceM += legM;
    if (onRouteFlags[i] && onRouteFlags[i + 1]) {
      onRouteDistanceM += legM;
    }
  }

  if (totalDistanceM <= 0) {
    final onRouteCount = onRouteFlags.where((flag) => flag).length;
    return onRouteCount / onRouteFlags.length;
  }

  return onRouteDistanceM / totalDistanceM;
}
