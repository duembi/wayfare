import 'package:core/core.dart';

/// Testlerde kullanılan, kontrol edilebilir bir [RoutingPort] sahtesi.
/// Gerçek Valhalla'ya gitmez — [nextResult] ile ne döneceği önceden
/// belirlenir, [callCount] ile debounce'ın gerçekten tek istek attığı
/// doğrulanır.
final class FakeRoutingPort implements RoutingPort {
  Result<RoutePlan, RoutingFailure> nextResult = const Ok(
    RoutePlan(segments: [], totalDistanceM: 1000, totalDurationS: 600),
  );

  int callCount = 0;

  @override
  Future<Result<RoutePlan, RoutingFailure>> route({
    required List<Waypoint> waypoints,
    required TravelMode mode,
  }) async {
    callCount++;
    return nextResult;
  }
}
