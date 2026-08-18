import 'dart:math' as math;

import 'package:core/domain/lat_lng.dart';
import 'package:core/logic/geo.dart';
import 'package:meta/meta.dart';

/// Yaya navigasyonu için rota-dışı (off-route) sayılma eşiği, metre.
///
/// 25 metre seçildi: GPS'in şehir içi "urban canyon" (yüksek bina arası)
/// koşullarında tipik doğruluğu 5-15 m'dir, buna kaldırım/karşı kaldırım
/// genişliği (~5-10 m) ve `RoutingPort`'un yola oturtma toleransı eklenince
/// 25 m, "gerçekten farklı bir sokakta/patikada" ile "GPS gürültüsü/kaldırım
/// karşısı" arasında makul bir ayrım çizgisi. Bisiklet/scooter için daha
/// geniş bir eşik gerekebilir (daha yüksek hız = daha geç algılamanın
/// bedeli daha büyük) ama bu paket şu an tek, tutucu bir varsayılan
/// tanımlıyor — modlara göre ayrıştırma ileride ihtiyaç doğarsa eklenir.
const double kOffRoutePedestrianThresholdM = 25;

/// [closestPointOnPath]'in sonucu.
@immutable
final class ClosestPointOnPath {
  /// [ClosestPointOnPath] oluşturur.
  const ClosestPointOnPath({
    required this.distanceM,
    required this.progressAlongRouteM,
  });

  /// Noktanın çoklu çizgiye en kısa (dik) mesafesi, metre.
  final double distanceM;

  /// Çoklu çizginin başından, noktanın izdüşüldüğü en yakın konuma kadar,
  /// çizgi boyunca kat edilen kümülatif mesafe, metre. Navigasyon
  /// reducer'ının "sıradaki manevraya kalan mesafe"yi hesaplaması için
  /// (bkz. `nav_reducer.dart`).
  final double progressAlongRouteM;
}

/// Bir noktanın (`point`), sıralı köşeleri `polyline` olan bir çoklu
/// çizgiye olan en yakın noktasını bulur: `polyline`'ın her ardışık köşe
/// çifti arasındaki doğru parçasına dik izdüşüm hesaplanır (izdüşüm parça
/// dışına taşarsa en yakın uç noktaya kenetlenir/clamp edilir), tüm
/// parçalar arasından en küçük mesafe seçilir.
///
/// Küresel (great-circle) değil, YEREL DÜZLEMSEL bir yaklaşım kullanır:
/// her parçanın başlangıç köşesini yerel orijin alıp enlem/boylam
/// farklarını dereceden metreye ölçekleyerek düzleme projekte eder. Bir
/// navigasyon oturumunun ardışık iki köşesi arasındaki mesafe (tipik
/// olarak onlarca-yüzlerce metre, nadiren birkaç km) için bu yaklaşımın
/// hatası önemsiz — buna karşılık tam küresel bir izdüşüm (great-circle
/// projeksiyonu) çözümünden çok daha basit ve hızlı. `geo.dart`'taki
/// [distanceMeters] (Haversine) burada iki yerde kullanılıyor: her
/// parçanın GERÇEK uzunluğunu (kümülatif ilerleme için) ve düzlemsel
/// ölçeklendirmede referans enlemi belirlemek için — yani "son mesafe
/// SONUCU" Haversine'e dayanıyor, sadece parça İÇİ izdüşüm hesaplaması
/// düzlemsel.
///
/// `polyline` boşsa `distanceM` `double.infinity` döner (hiçbir şeye
/// yakın olmayan bir nokta gibi davranılır — çağıran taraf bunu "rota
/// yok" olarak ele almalı). Tek köşeli bir `polyline` için o köşeye olan
/// düz mesafe döner.
ClosestPointOnPath closestPointOnPath(LatLng point, List<LatLng> polyline) {
  if (polyline.isEmpty) {
    return const ClosestPointOnPath(
      distanceM: double.infinity,
      progressAlongRouteM: 0,
    );
  }
  if (polyline.length == 1) {
    return ClosestPointOnPath(
      distanceM: distanceMeters(point, polyline.first),
      progressAlongRouteM: 0,
    );
  }

  var bestDistance = double.infinity;
  var bestProgress = 0.0;
  var cumulative = 0.0;

  for (var i = 0; i < polyline.length - 1; i++) {
    final a = polyline[i];
    final b = polyline[i + 1];
    final segmentLengthM = distanceMeters(a, b);

    // Yerel düzlemsel projeksiyon: a'yı orijin al. Referans enlem olarak
    // a.latitude kullanılıyor — parça kısa olduğundan (tipik navigasyon
    // köşeleri arası birkaç-onlarca metre) bu, parça boyunca boylam
    // ölçeğindeki sapmayı ihmal edilebilir kılıyor.
    const metersPerDegreeLat = 111320.0;
    final metersPerDegreeLon =
        metersPerDegreeLat * math.cos(a.latitude * math.pi / 180);

    final bx = (b.longitude - a.longitude) * metersPerDegreeLon;
    final by = (b.latitude - a.latitude) * metersPerDegreeLat;
    final px = (point.longitude - a.longitude) * metersPerDegreeLon;
    final py = (point.latitude - a.latitude) * metersPerDegreeLat;

    final abLenSq = bx * bx + by * by;
    var t = abLenSq == 0 ? 0.0 : (px * bx + py * by) / abLenSq;
    t = t.clamp(0.0, 1.0);

    final closestX = t * bx;
    final closestY = t * by;
    final dx = px - closestX;
    final dy = py - closestY;
    final distance = math.sqrt(dx * dx + dy * dy);

    if (distance < bestDistance) {
      bestDistance = distance;
      bestProgress = cumulative + segmentLengthM * t;
    }
    cumulative += segmentLengthM;
  }

  return ClosestPointOnPath(
    distanceM: bestDistance,
    progressAlongRouteM: bestProgress,
  );
}

/// [location], [polyline]'a [thresholdM]'den daha uzaksa `true` — Task 3'ün
/// "rota dışı mı?" kararı. Varsayılan eşik [kOffRoutePedestrianThresholdM].
bool isOffRoute(
  LatLng location,
  List<LatLng> polyline, {
  double thresholdM = kOffRoutePedestrianThresholdM,
}) {
  return closestPointOnPath(location, polyline).distanceM > thresholdM;
}
