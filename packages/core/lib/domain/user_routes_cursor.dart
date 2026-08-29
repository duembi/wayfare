import 'package:core/domain/followed_user.dart';
import 'package:core/domain/route_list_item.dart';
import 'package:core/domain/route_summary.dart';
import 'package:meta/meta.dart';

/// `RoutesPort.getUserRoutes`/`getFollowingFeed`/`SocialPort.listFollowers`/
/// `listFollowing`'in keyset (cursor tabanlı) sayfalama imleci — backlog:
/// "Profildeki rota listesi sayfalanmıyor" (`discover_routes`'un AYNI
/// gerekçeli notu, bkz. `DiscoverRoutesCursor`). Hepsinin sıralaması da
/// `order by created_at desc, id desc` OLDUĞUNDAN (Faz 4, Sprint 4.2 —
/// `getFollowingFeed` kronolojik bir akış, kişiselleştirme skoru
/// kullanmıyor; Sprint 4.1'in takipçi/takip edilen listesi de AYNI şekilde
/// kronolojik) AYNI iki alanlı imleç tekrar kullanılıyor, dördüncü bir
/// cursor tipi icat edilmedi.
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

  /// Bir sayfanın SON `FollowedUser`'ından (takipçi/takip edilen listesi)
  /// bir sonraki sayfanın imlecini kurar — `id` burada [FollowedUser.
  /// followId]'dir ([FollowedUser.userId] DEĞİL), çünkü sıralama
  /// `follows` tablosunun kendi satırları üzerinden.
  factory UserRoutesCursor.fromFollowedUser(FollowedUser last) =>
      UserRoutesCursor(createdAt: last.followedAt, id: last.followId);

  /// Son görülen satırın oluşturulma zamanı.
  final DateTime createdAt;

  /// Son görülen satırın kimliği — `created_at` eşitliğinde tie-break için.
  final String id;
}
