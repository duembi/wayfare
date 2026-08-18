import 'package:core/domain/domain.dart';
import 'package:core/logic/path_distance.dart';

/// Bir manevranın "tamamlandı" sayılması için, hesaplanan mesafenin
/// altına inmesi gereken eşik, metre. Sıfır değil, küçük bir pozitif değer
/// seçildi — GPS örnekleme aralığı (tipik 1 sn) içinde kullanıcı bu
/// mesafeyi zaten geçebileceğinden, tam `<= 0`'ı beklemek bazı tick'lerde
/// manevrayı hiç "yakalamadan" atlamaya yol açabilirdi.
const double kManeuverArrivalThresholdM = 15;

/// `NavOffRoute.since` bu süreyi aştığında `NavRerouting`'e geçilir.
///
/// 10 saniye seçildi: yaya hızında (~1.4 m/s) bu süre boyunca sapmış
/// olmak ~14 m ek sapma demektir — tek bir GPS sıçramasından (jump)
/// ayırt etmeye yetecek kadar uzun, ama kullanıcıyı uzun süre yanlış
/// talimatlarla baş başa bırakmayacak kadar kısa.
const Duration kRerouteThreshold = Duration(seconds: 10);

/// Aktif navigasyon durum makinesinin TEK geçiş fonksiyonu — bkz.
/// `docs/01_MIMARI_VE_TEKNOLOJI.md` §4.2. Saf (pure): sadece verilen
/// [state] ve [event]'e bakar, hiçbir I/O yapmaz (ağ, saat okuma,
/// `DateTime.now()` YOK — zaman bilgisi HER ZAMAN [LocationTick.timestamp]
/// üzerinden olaya taşınır). Bu saflık, `reduce`'u hem test etmeyi (girdi
/// -> çıktı, yan etkisiz) hem de bir Riverpod `Notifier`'ın içine
/// (gelecek bir sprint'in işi) sarmalamayı basitleştirir.
///
/// `sealed class`'lar üzerinde `switch ((state, event))` deseni doc'un
/// önerdiği idiyom: `NavState` veya `NavEvent`'e yeni bir varyant
/// eklendiğinde derleyici bu switch'i (ve ona dayanan her switch'i)
/// eksik-case hatasıyla işaretler.
///
/// Aşağıdaki case'ler SADECE anlamlı geçişleri listeler; task'ın kendi
/// ifadesiyle ("her state, her event'e karşı tanımlı, mantıklı bir tepki
/// vermeli — bu tepki genellikle 'aynı durumda kal' olabilir") anlamsız
/// kombinasyonlar (ör. `NavIdle` + `LocationTick`, `NavArrived` +
/// `ManeuverReached`) sondaki `_ => state` joker case'ine düşer ve durumu
/// DEĞİŞTİRMEDEN döner. Bu, switch'i 6 durum x 9 olay = 54 kombinasyonu
/// tek tek yazmak zorunda bırakmadan yine de tam (exhaustive) kılar —
/// Dart'ın örüntü eşleştirmesi joker bir son case'i geçerli bir
/// tamlık kanıtı olarak kabul eder.
NavState reduce(NavState state, NavEvent event) => switch ((state, event)) {
  (NavIdle _, NavRequested _) => const NavPlanning(),
  (NavIdle _, final StartNav e) => _startActive(e.plan),

  (NavPlanning _, final StartNav e) => _startActive(e.plan),
  (NavPlanning _, NavCancelled _) => const NavIdle(),

  (NavActive _, final StartNav e) => _startActive(e.plan),
  (final NavActive a, final LocationTick e) => _advanceActive(a, e),
  (final NavActive a, ManeuverReached _) => _forceAdvanceManeuver(a),
  (final NavActive a, DeviatedFromPath _) => NavOffRoute(
    plan: a.plan,
    currentManeuverIndex: a.currentManeuverIndex,
    since: Duration.zero,
  ),
  (final NavActive a, DestinationReached _) => NavArrived(_summaryFrom(a.plan)),
  (NavActive _, NavCancelled _) => const NavIdle(),

  (NavRerouting _, final StartNav e) => _startActive(e.plan),
  (NavRerouting _, final RouteRecalculated e) => _startActive(e.plan),
  (final NavRerouting r, DestinationReached _) => NavArrived(
    _summaryFrom(r.stale),
  ),
  (NavRerouting _, NavCancelled _) => const NavIdle(),

  (NavOffRoute _, final StartNav e) => _startActive(e.plan),
  (final NavOffRoute o, final LocationTick e) => _advanceOffRoute(o, e),
  (final NavOffRoute o, DeviationPersisted _) => NavRerouting(o.plan),
  (final NavOffRoute o, DestinationReached _) => NavArrived(
    _summaryFrom(o.plan),
  ),
  (NavOffRoute _, NavCancelled _) => const NavIdle(),

  (NavArrived _, NavRequested _) => const NavPlanning(),
  (NavArrived _, final StartNav e) => _startActive(e.plan),
  (NavArrived _, NavCancelled _) => const NavIdle(),

  _ => state,
};

/// Yeni bir plan takip edilmeye başlanırken (`StartNav`/`RouteRecalculated`)
/// ilk `NavActive`'i kurar. Plan hiç manevra taşımıyorsa (ör. elle
/// oluşturulmuş bir test planı) sıradaki manevra olarak TÜM rotanın kalan
/// mesafesini kullanır — bkz. [_advanceActive] doc'u, aynı geri düşüş
/// (fallback) orada da uygulanıyor.
NavState _startActive(RoutePlan plan) {
  final maneuvers = _flattenManeuvers(plan);
  if (maneuvers.isEmpty) {
    if (plan.totalDistanceM <= 0) {
      return NavArrived(_summaryFrom(plan));
    }
    return NavActive(plan, 0, plan.totalDistanceM);
  }
  return NavActive(plan, 0, maneuvers.first.distanceM);
}

/// `NavActive` + `LocationTick` — bu reducer'ın kalbi. Üç şeyi tek
/// hesaplamada (konumun rota çoklu çizgisine izdüşümü) birleştirir:
///
/// 1. **Rota dışı mı?** İzdüşüm mesafesi [kOffRoutePedestrianThresholdM]'i
///    aşıyorsa `NavOffRoute`'a geçilir.
/// 2. **Sıradaki manevraya kalan mesafe.** `distanceToNextManeuverM`
///    önceki değerden bir DELTA çıkararak DEĞİL, her tick'te konumun rota
///    üzerindeki kümülatif ilerlemesinden (`progressAlongRouteM`) SIFIRDAN
///    yeniden hesaplanarak güncellenir — GPS tick'leri arasında kayıp
///    örnekler veya düzensiz aralıklar olsa bile tutarlı kalır (aksi halde
///    "aradaki tick kaçtıysa mesafe kimin sorumluluğunda azalır" sorusu
///    doğardı).
/// 3. **Manevra ilerlemesi.** Kalan mesafe [kManeuverArrivalThresholdM]'in
///    altına inince `currentManeuverIndex` bir artar; bu SON manevraysa
///    `NavArrived`'a geçilir.
///
/// `plan`'ın hiç manevrası yoksa (bkz. `RouteSegment.maneuvers` doc'u —
/// elle oluşturulmuş planlarda boş olabilir), tek "manevra" rotanın
/// tamamı gibi ele alınır: kalan mesafe `totalDistanceM -
/// progressAlongRouteM`, eşiğin altına inince doğrudan `NavArrived`.
NavState _advanceActive(NavActive a, LocationTick tick) {
  final closest = closestPointOnPath(tick.location, a.plan.fullPolyline);

  if (closest.distanceM > kOffRoutePedestrianThresholdM) {
    return NavOffRoute(
      plan: a.plan,
      currentManeuverIndex: a.currentManeuverIndex,
      since: Duration.zero,
      lastTickAt: tick.timestamp,
    );
  }

  final maneuvers = _flattenManeuvers(a.plan);
  if (maneuvers.isEmpty) {
    final remaining = a.plan.totalDistanceM - closest.progressAlongRouteM;
    if (remaining <= kManeuverArrivalThresholdM) {
      return NavArrived(_summaryFrom(a.plan));
    }
    return NavActive(a.plan, 0, remaining < 0 ? 0 : remaining);
  }

  final cumulative = _cumulativeManeuverDistances(maneuvers);
  final index = a.currentManeuverIndex.clamp(0, maneuvers.length - 1);
  final distanceToCurrent = cumulative[index] - closest.progressAlongRouteM;

  if (distanceToCurrent > kManeuverArrivalThresholdM) {
    return NavActive(
      a.plan,
      index,
      distanceToCurrent < 0 ? 0 : distanceToCurrent,
    );
  }

  final nextIndex = index + 1;
  if (nextIndex >= maneuvers.length) {
    return NavArrived(_summaryFrom(a.plan));
  }
  final distanceToNext = cumulative[nextIndex] - closest.progressAlongRouteM;
  return NavActive(a.plan, nextIndex, distanceToNext < 0 ? 0 : distanceToNext);
}

/// `NavOffRoute` + `LocationTick`. Rotaya geri dönüldüyse
/// [_advanceActive]'e devrederek `NavActive`'i normal mesafe hesabıyla
/// yeniden kurar (üçüncü alan olan `distanceToNextManeuverM` için verilen
/// `0` bir yer tutucudur, `_advanceActive` içinde konumdan yeniden
/// hesaplanır). Hâlâ rota dışındaysa, [LocationTick.timestamp] ile
/// [NavOffRoute.lastTickAt] arasındaki farkı [NavOffRoute.since]'e
/// ekleyerek birikimi sürdürür; [kRerouteThreshold]'i aşınca
/// `NavRerouting`'e geçer.
NavState _advanceOffRoute(NavOffRoute o, LocationTick tick) {
  final closest = closestPointOnPath(tick.location, o.plan.fullPolyline);

  if (closest.distanceM <= kOffRoutePedestrianThresholdM) {
    return _advanceActive(NavActive(o.plan, o.currentManeuverIndex, 0), tick);
  }

  final lastTickAt = o.lastTickAt;
  final delta = lastTickAt == null
      ? Duration.zero
      : tick.timestamp.difference(lastTickAt);
  final newSince = o.since + (delta.isNegative ? Duration.zero : delta);

  if (newSince >= kRerouteThreshold) {
    return NavRerouting(o.plan);
  }

  return NavOffRoute(
    plan: o.plan,
    currentManeuverIndex: o.currentManeuverIndex,
    since: newSince,
    lastTickAt: tick.timestamp,
  );
}

/// `NavActive` + `ManeuverReached` (dışa açık/override yol — bkz.
/// `nav_event.dart`). Konum bilgisi olmadığından mesafeyi yeniden
/// hesaplayamaz; bunun yerine sıradaki manevranın TAM uzunluğunu
/// başlangıç değeri olarak kullanır.
NavState _forceAdvanceManeuver(NavActive a) {
  final maneuvers = _flattenManeuvers(a.plan);
  if (maneuvers.isEmpty) {
    return NavArrived(_summaryFrom(a.plan));
  }
  final next = a.currentManeuverIndex + 1;
  if (next >= maneuvers.length) {
    return NavArrived(_summaryFrom(a.plan));
  }
  return NavActive(a.plan, next, maneuvers[next].distanceM);
}

/// `plan.segments`'teki tüm manevraları, bacak sırasına göre tek bir
/// düzleştirilmiş listede toplar — `NavActive.currentManeuverIndex` bu
/// listeye göre indekslenir.
List<Maneuver> _flattenManeuvers(RoutePlan plan) => [
  for (final segment in plan.segments) ...segment.maneuvers,
];

/// [maneuvers]'ın kümülatif (prefix-sum) mesafelerini döner:
/// `result[i]` = rota başlangıcından `maneuvers[i]`'in BİTİŞİNE kadar
/// olan toplam mesafe. `closestPointOnPath`'in döndürdüğü
/// `progressAlongRouteM` ile aynı birim/referans noktasını paylaşır, bu
/// yüzden ikisi doğrudan çıkarılabilir.
List<double> _cumulativeManeuverDistances(List<Maneuver> maneuvers) {
  final result = <double>[];
  var sum = 0.0;
  for (final maneuver in maneuvers) {
    sum += maneuver.distanceM;
    result.add(sum);
  }
  return result;
}

/// Bir `RoutePlan`'ın toplamlarından `NavCompletionSummary` üretir.
///
/// Bilinçli basitleştirme: burada `plan`'ın PLANLANAN toplamları
/// kullanılıyor, kullanıcının GERÇEKTE kat ettiği mesafe/süre değil (ör.
/// dolambaçlı yürüyüş, duraklamalar). Gerçek zamanlı iz kaydı (actual
/// distance/duration tracking) bu görevin kapsamı dışında, gelecekteki
/// bir Faz 3 sprint'inin işi — bkz. görev raporundaki "sonraki sprint"
/// notu.
NavCompletionSummary _summaryFrom(RoutePlan plan) => NavCompletionSummary(
  distanceM: plan.totalDistanceM,
  durationS: plan.totalDurationS,
  elevationGainM: plan.elevationGainM,
);
