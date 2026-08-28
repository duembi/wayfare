import 'package:core/domain/route_list_item.dart';
import 'package:meta/meta.dart';

/// `RoutesPort.getUserRoutes`'un keyset (cursor tabanlı) sayfalama imleci
/// — backlog: "Profildeki rota listesi sayfalanmıyor" (`discover_routes`'un
/// AYNI gerekçeli notu, bkz. `DiscoverRoutesCursor`). `order by created_at
/// desc, id desc` sıralamasıyla BİREBİR aynı iki alanı taşır.
@immutable
final class UserRoutesCursor {
  /// [UserRoutesCursor] oluşturur.
  const UserRoutesCursor({required this.createdAt, required this.id});

  /// Bir sayfanın SON `RouteListItem`'ından bir sonraki sayfanın imlecini
  /// kurar.
  factory UserRoutesCursor.fromLast(RouteListItem last) =>
      UserRoutesCursor(createdAt: last.createdAt, id: last.id);

  /// Son görülen satırın oluşturulma zamanı.
  final DateTime createdAt;

  /// Son görülen satırın kimliği — `created_at` eşitliğinde tie-break için.
  final String id;
}
