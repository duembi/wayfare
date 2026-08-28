import 'package:core/domain/route_summary.dart';
import 'package:meta/meta.dart';

/// `RoutesPort.discoverRoutes`'un keyset (cursor tabanlı) sayfalama imleci
/// — backlog: "discover_routes basit LIMIT/OFFSET sayfalama kullanıyor".
/// `discover_routes` RPC'sinin `order by final_score desc, created_at
/// desc, id desc` sıralamasıyla BİREBİR aynı üç alanı taşır (bkz.
/// `0011_discover_personalization.sql`) — bir sonraki sayfa "bu satırdan
/// SONRA gelenler" olarak istenir, "N. satırdan itibaren" (OFFSET) değil.
///
/// [score] alanı ham `hotness` DEĞİL — Faz 4, Sprint 4.2'den beri
/// `final_score` (`0.5×hotness + 0.3×proximity + 0.2×affinity`) taşıyor,
/// çünkü sıralama artık BUNA göre. `hotness`'ın kendisi (RouteSummary'de
/// hâlâ var) ÖNCEDEN hesaplanıp saklanan bir sütunken, final_score
/// SORGUYA ÖZGÜ (konum/çağıranın kimliği) girdilere bağlı olduğundan her
/// çağrıda yeniden hesaplanıyor — cursor bu YENİDEN HESAPLANAN değeri
/// taşımalı, aksi halde sayfa 2 isteği yanlış bir referans noktasıyla
/// karşılaştırma yapar.
@immutable
final class DiscoverRoutesCursor {
  /// [DiscoverRoutesCursor] oluşturur.
  const DiscoverRoutesCursor({
    required this.score,
    required this.createdAt,
    required this.id,
  });

  /// Bir sayfanın SON `RouteSummary`'sinden bir sonraki sayfanın imlecini
  /// kurar — çağıran tarafın (`DiscoveryController`) tek başına
  /// hatırlaması gereken tek şey bu, üç alanı elle taşımasına gerek yok.
  factory DiscoverRoutesCursor.fromLast(RouteSummary last) =>
      DiscoverRoutesCursor(
        score: last.finalScore,
        createdAt: last.createdAt,
        id: last.id,
      );

  /// Son görülen satırın kişiselleştirilmiş sıralama skoru (`final_score`).
  final double score;

  /// Son görülen satırın oluşturulma zamanı.
  final DateTime createdAt;

  /// Son görülen satırın kimliği — score+created_at eşitliğinde tie-break
  /// için (bkz. dosya başı doc'u).
  final String id;
}
