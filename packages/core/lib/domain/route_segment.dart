import 'package:core/domain/lat_lng.dart';
import 'package:core/domain/maneuver.dart';
import 'package:meta/meta.dart';

/// İki ardışık waypoint arasında, yol/patika ağına oturtulmuş (snapped) tek
/// bir bacak. RoutingPort.route `n` waypoint için `n - 1` segment döner.
@immutable
final class RouteSegment {
  /// [RouteSegment] oluşturur.
  const RouteSegment({
    required this.polyline,
    required this.distanceM,
    required this.durationS,
    required this.maneuvers,
  });

  /// Yola oturtulmuş, sıralı koordinat dizisi.
  final List<LatLng> polyline;

  /// Bacak mesafesi, metre.
  final double distanceM;

  /// Tahmini süre, saniye.
  final double durationS;

  /// Bu bacak boyunca sırayla izlenecek dönüş-dönüş talimatları (Sprint
  /// 3.1) — Valhalla `legs[].maneuvers[]`'tan. Valhalla her zaman en az bir
  /// (başlangıç) manevra döndürür, ama bu tip elle oluşturulan
  /// `RouteSegment`'lerle de kullanılabildiğinden (ör. testler) boş liste
  /// olabilir; navigasyon reducer'ı (`reduce`, `packages/core/lib/logic/
  /// nav_reducer.dart`) bunu ele alır.
  final List<Maneuver> maneuvers;
}
