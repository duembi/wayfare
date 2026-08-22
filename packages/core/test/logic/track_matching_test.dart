import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  // Ekvator boyunca, sadece boylamı değişen düz bir hat — diğer navigasyon
  // testleriyle (`nav_reducer_test.dart`, `navigation_controller_test.dart`)
  // aynı gerekçe: mesafeler elle doğrulanabilir kalsın diye.
  const start = LatLng(latitude: 0, longitude: 0);
  const end = LatLng(latitude: 0, longitude: 0.01);

  RoutePlan buildPlan() => RoutePlan(
    segments: [
      RouteSegment(
        polyline: const [start, end],
        distanceM: distanceMeters(start, end),
        durationS: 600,
        maneuvers: const [],
      ),
    ],
    totalDistanceM: distanceMeters(start, end),
    totalDurationS: 600,
  );

  LatLng onRoutePoint(double fraction) => LatLng(
    latitude: 0,
    longitude: start.longitude + (end.longitude - start.longitude) * fraction,
  );

  // Çoklu çizgiden ~111 m uzak — kOffRoutePedestrianThresholdM (25 m) çok
  // üzerinde, `navigation_controller_test.dart`'taki aynı kaçış noktası.
  const offRoutePoint = LatLng(latitude: 0.001, longitude: 0.005);

  group('onRouteFraction', () {
    test('boş iz -> 0.0', () {
      expect(onRouteFraction(buildPlan(), const []), 0.0);
    });

    test('tamamı rotada -> 1.0', () {
      final plan = buildPlan();
      final track = [
        TrackPoint(location: onRoutePoint(0), timestamp: DateTime.now()),
        TrackPoint(location: onRoutePoint(0.5), timestamp: DateTime.now()),
        TrackPoint(location: onRoutePoint(1), timestamp: DateTime.now()),
      ];

      expect(onRouteFraction(plan, track), 1.0);
    });

    test('tamamı rota dışı -> 0.0', () {
      final plan = buildPlan();
      final track = [
        TrackPoint(location: offRoutePoint, timestamp: DateTime.now()),
        TrackPoint(location: offRoutePoint, timestamp: DateTime.now()),
      ];

      expect(onRouteFraction(plan, track), 0.0);
    });

    test('kısmi kapsama -> doğru oran', () {
      final plan = buildPlan();
      final track = [
        TrackPoint(location: onRoutePoint(0), timestamp: DateTime.now()),
        TrackPoint(location: onRoutePoint(0.3), timestamp: DateTime.now()),
        TrackPoint(location: offRoutePoint, timestamp: DateTime.now()),
        TrackPoint(location: offRoutePoint, timestamp: DateTime.now()),
      ];

      // 4 noktadan 2'si rotada -> 0.5.
      expect(onRouteFraction(plan, track), 0.5);
    });

    test('boş plan (fullPolyline boş) -> her nokta rota dışı sayılır', () {
      const emptyPlan = RoutePlan(
        segments: [],
        totalDistanceM: 0,
        totalDurationS: 0,
      );
      final track = [
        TrackPoint(location: onRoutePoint(0), timestamp: DateTime.now()),
      ];

      expect(onRouteFraction(emptyPlan, track), 0.0);
    });
  });
}
