import 'package:core/domain/route_plan.dart';
import 'package:core/domain/track_point.dart';
import 'package:core/logic/path_distance.dart';

/// Kaydedilen bir [track]'ın ne kadarının [plan]'ın planlanmış rotasını
/// GERÇEKTEN takip ettiğini hesaplar (Faz 3 "map matching") — 0.0 (hiç
/// rotada değil) ile 1.0 (tamamı rotada) arasında bir oran.
///
/// Saf ve basit bir yaklaşım kullanır: her [TrackPoint] için, ZATEN var
/// olan [closestPointOnPath] primitive'i (bkz. `path_distance.dart`) ile
/// `plan.fullPolyline`'a olan dik mesafe hesaplanır; bu mesafe
/// [kOffRoutePedestrianThresholdM]'i AŞMIYORSA nokta "rotada" sayılır —
/// `NavigationController`'ın canlı rota-dışı tespitinde kullandığı AYNI
/// eşik, ayrı bir sabit icat edilmedi (tutarlılık: bir kullanıcı navigasyon
/// sırasında "rota dışı" uyarısı hiç ALMADIYSA, tamamlama özetinde de
/// %100 rotada görmeli).
///
/// Nokta-bazlı bir oran — rota üzerindeki MESAFE ağırlıklı bir kapsama
/// (ör. iki nokta arası uzun bir boşlukta rotadan sapılmışsa bunun
/// hafife alınması) BİLEREK hesaplanmadı: `TrackPoint`'ler
/// `NavigationController`'ın `positionStream()`'inden GPS örnekleme
/// aralığında (tipik olarak birkaç saniyede bir, `distanceFilter`'a bağlı)
/// geldiğinden, örnekler zaten kabaca zaman/mesafe açısından düzenli —
/// basit bir nokta oranı, ek karmaşıklığı haklı çıkaracak kadar farklı bir
/// sonuç vermez.
///
/// [track] boşsa `0.0` döner (ne "tamamı rotada" ne "hiç rotada değil" —
/// hesaplanacak veri yok, çağıran taraf bunu ayrıca ele almalı, ör.
/// "henüz iz kaydı yok" mesajı).
double onRouteFraction(RoutePlan plan, List<TrackPoint> track) {
  if (track.isEmpty) return 0;

  final polyline = plan.fullPolyline;
  var onRouteCount = 0;
  for (final point in track) {
    final closest = closestPointOnPath(point.location, polyline);
    if (closest.distanceM <= kOffRoutePedestrianThresholdM) {
      onRouteCount++;
    }
  }
  return onRouteCount / track.length;
}
