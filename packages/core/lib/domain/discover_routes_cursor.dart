import 'package:core/domain/route_summary.dart';
import 'package:meta/meta.dart';

/// `RoutesPort.discoverRoutes`'un keyset (cursor tabanlı) sayfalama
/// imleci — backlog: "discover_routes basit LIMIT/OFFSET sayfalama
/// kullanıyor". `discover_routes` RPC'sinin `order by hotness desc,
/// created_at desc, id desc` sıralamasıyla BİREBİR aynı üç alanı taşır
/// (bkz. `0007_discover_routes_keyset.sql`) — bir sonraki sayfa
/// "bu satırdan SONRA gelenler" olarak istenir, "N. satırdan itibaren"
/// (OFFSET) değil.
@immutable
final class DiscoverRoutesCursor {
  /// [DiscoverRoutesCursor] oluşturur.
  const DiscoverRoutesCursor({
    required this.hotness,
    required this.createdAt,
    required this.id,
  });

  /// Bir sayfanın SON `RouteSummary`'sinden bir sonraki sayfanın imlecini
  /// kurar — çağıran tarafın (`DiscoveryController`) tek başına
  /// hatırlaması gereken tek şey bu, üç alanı elle taşımasına gerek yok.
  factory DiscoverRoutesCursor.fromLast(RouteSummary last) =>
      DiscoverRoutesCursor(
        hotness: last.hotness,
        createdAt: last.createdAt,
        id: last.id,
      );

  /// Son görülen satırın hotness skoru.
  final double hotness;

  /// Son görülen satırın oluşturulma zamanı.
  final DateTime createdAt;

  /// Son görülen satırın kimliği — hotness+created_at eşitliğinde
  /// tie-break için (bkz. dosya başı doc'u).
  final String id;
}
