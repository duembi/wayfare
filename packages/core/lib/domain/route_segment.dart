import 'package:core/domain/lat_lng.dart';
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
  });

  /// Yola oturtulmuş, sıralı koordinat dizisi.
  final List<LatLng> polyline;

  /// Bacak mesafesi, metre.
  final double distanceM;

  /// Tahmini süre, saniye.
  final double durationS;
}
