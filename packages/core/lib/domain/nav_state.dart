import 'package:core/domain/nav_completion_summary.dart';
import 'package:core/domain/route_plan.dart';

/// Aktif bir navigasyon oturumunun sonlu durum makinesi — bkz.
/// `docs/01_MIMARI_VE_TEKNOLOJI.md` §4.2 "Riverpod 3.x global + navigasyon
/// için elle yazılmış sealed durum makinesi". O bölümdeki kod örneği
/// AÇIKLAYICI bir taslaktı (tam/eksiksiz değildi); bu dosya ve
/// `nav_event.dart` + `packages/core/lib/logic/nav_reducer.dart` o taslağın
/// eksiksiz, tam test edilmiş halidir. Taslaktan kasıtlı sapmalar için
/// dosya içindeki ilgili sınıfların doc'larına bakın (özellikle
/// [NavOffRoute] — taslakta sadece `since` taşıyordu).
///
/// `sealed` sayesinde bu hiyerarşiye yeni bir durum eklendiğinde, üzerinde
/// switch yapan HER yer (başta `reduce`) derleme zamanında eksik case
/// hatası verir — navigasyon gibi hata affetmeyen bir alanda kasıtlı bir
/// güvenlik ağı.
sealed class NavState {
  const NavState();
}

/// Navigasyon kapalı — hiçbir rota takip edilmiyor. Başlangıç ve
/// varış/iptal sonrası dönüş durumu.
final class NavIdle extends NavState {
  /// [NavIdle] oluşturur.
  const NavIdle();
}

/// Kullanıcı navigasyon başlatmak istedi, rota hesabı
/// (`RoutingPort.route`) sürüyor — henüz elde bir `RoutePlan` yok.
///
/// Bu paketin (`packages/core`) saf `reduce` fonksiyonu, gerçek
/// `RoutingPort` çağrısını YAPMAZ (Ports & Adapters sınırı — bkz.
/// `nav_event.dart` dosya başı doc'u); bu durum, o çağrıyı yapan üst
/// katmanın (gelecek bir Faz 3 sprint'inin Riverpod controller'ı) "bekleme"
/// ekranını göstermesi için var.
final class NavPlanning extends NavState {
  /// [NavPlanning] oluşturur.
  const NavPlanning();
}

/// Aktif navigasyon: bir [plan] takip ediliyor.
final class NavActive extends NavState {
  /// [NavActive] oluşturur.
  const NavActive(
    this.plan,
    this.currentManeuverIndex,
    this.distanceToNextManeuverM,
  );

  /// Takip edilen rota.
  final RoutePlan plan;

  /// `plan.segments`'in tüm bacaklarındaki manevraların (bkz.
  /// `RouteSegment.maneuvers`) baştan sona düzleştirilmiş listesinde,
  /// şu an yürütülmekte olan manevranın indeksi.
  final int currentManeuverIndex;

  /// Mevcut konumdan [currentManeuverIndex]'teki manevranın bittiği (bir
  /// sonraki manevranın başladığı) noktaya kalan, rota üzerinden ölçülen
  /// mesafe, metre. `reduce` her `LocationTick`'te bunu konumu plan
  /// çoklu çizgisine izdüşürerek YENİDEN HESAPLAR (bir öncekinden fark
  /// alarak azaltmaz) — bkz. `nav_reducer.dart` doc'u.
  final double distanceToNextManeuverM;
}

/// Sapma sonrası yeniden rota hesaplanıyor (`RoutingPort.route` sürüyor).
///
/// [stale], sapılan ANDAKİ eski/geçersiz planı taşır — sunum katmanı bunu
/// "eski rota"yı soluk çizerken yeni rota gelene kadar göstermek için
/// kullanabilir.
final class NavRerouting extends NavState {
  /// [NavRerouting] oluşturur.
  const NavRerouting(this.stale);

  /// Sapıldığı anda takip edilmekte olan, artık geçersiz sayılan plan.
  final RoutePlan stale;
}

/// Kullanıcı planlanan rotadan saptı.
///
/// **Taslaktan sapma:** `docs/01_MIMARI_VE_TEKNOLOJI.md`'deki örnek sadece
/// `final Duration since` taşıyordu. Bu, taslağın söylediği gibi
/// "açıklayıcı, eksiksiz değil" bir kod parçasıydı — pratikte üç sorunu
/// çözümsüz bırakıyordu:
/// 1. `NavRerouting.stale` bir `RoutePlan` gerektirir; sapma sırasında
///    hangi planın takip edilmekte olduğu bir yerde saklanmazsa, eşik
///    aşıldığında `NavRerouting`'e geçiş için plan kaybolur.
/// 2. Kullanıcı tekrar rotaya dönerse `NavActive`'e geri dönmek için
///    hangi manevra indeksinde kalındığı bilinmeli.
/// 3. `since`'i ardışık `LocationTick`'ler arasında BİRİKTİRMEK
///    (duvar saatini okumadan, saf kalmak için) için son işlenen tick'in
///    zaman damgası bir yerde tutulmalı.
///
/// Bu yüzden [plan], [currentManeuverIndex] ve [lastTickAt] eklendi.
final class NavOffRoute extends NavState {
  /// [NavOffRoute] oluşturur.
  const NavOffRoute({
    required this.plan,
    required this.currentManeuverIndex,
    required this.since,
    this.lastTickAt,
  });

  /// Sapma anında takip edilmekte olan plan — rotaya geri dönülürse
  /// `NavActive`'i yeniden kurmak, aşılırsa `NavRerouting.stale`'i
  /// doldurmak için taşınır.
  final RoutePlan plan;

  /// Sapma anındaki `NavActive.currentManeuverIndex` — rotaya geri
  /// dönülürse aynı manevradan devam edilir.
  final int currentManeuverIndex;

  /// Bu durumun kesintisiz ne kadar süredir sürdüğü — bir eşiği
  /// (`nav_reducer.dart`'taki reroute eşiği) aştığında `NavRerouting`'e
  /// geçilir.
  final Duration since;

  /// En son işlenen `LocationTick`'in zaman damgası — bir sonraki tick
  /// geldiğinde [since]'e eklenecek deltayı hesaplamak için. `null` ise
  /// (ör. bu duruma bir `LocationTick` değil `DeviatedFromPath` olayıyla
  /// girildiyse) bir sonraki tick, delta EKLEMEDEN sadece bu alanı kendi
  /// zaman damgasıyla doldurur — başlangıç referansı olmadan bir delta
  /// icat edilmez.
  final DateTime? lastTickAt;
}

/// Navigasyon başarıyla tamamlandı; [summary] tamamlanma istatistiklerini
/// taşır.
final class NavArrived extends NavState {
  /// [NavArrived] oluşturur.
  const NavArrived(this.summary);

  /// Tamamlanan oturumun özeti.
  final NavCompletionSummary summary;
}
