import 'package:core/domain/route_list_item.dart';
import 'package:core/domain/route_summary.dart';
import 'package:meta/meta.dart';

/// `RoutesPort.getUserRoutes`/`getFollowingFeed`'in keyset (cursor
/// tabanlı) sayfalama imleci — backlog: "Profildeki rota listesi
/// sayfalanmıyor" (`discover_routes`'un AYNI gerekçeli notu, bkz.
/// `DiscoverRoutesCursor`). İkisinin sıralaması da `order by created_at
/// desc, id desc` OLDUĞUNDAN (Faz 4, Sprint 4.2 — `getFollowingFeed`
/// kronolojik bir akış, kişiselleştirme skoru kullanmıyor) AYNI iki alanlı
/// imleç tekrar kullanılıyor, üçüncü bir cursor tipi icat edilmedi.
@immutable
final class UserRoutesCursor {
  /// [UserRoutesCursor] oluşturur.
  const UserRoutesCursor({required this.createdAt, required this.id});

  /// Bir sayfanın SON `RouteListItem`'ından (profil rota listesi) bir
  /// sonraki sayfanın imlecini kurar.
  factory UserRoutesCursor.fromLast(RouteListItem last) =>
      UserRoutesCursor(createdAt: last.createdAt, id: last.id);

  /// Bir sayfanın SON `RouteSummary`'sinden (takip akışı) bir sonraki
  /// sayfanın imlecini kurar — `fromLast`'in `RouteSummary` karşılığı.
  factory UserRoutesCursor.fromRouteSummary(RouteSummary last) =>
      UserRoutesCursor(createdAt: last.createdAt, id: last.id);

  /// Son görülen satırın oluşturulma zamanı.
  final DateTime createdAt;

  /// Son görülen satırın kimliği — `created_at` eşitliğinde tie-break için.
  final String id;
}
