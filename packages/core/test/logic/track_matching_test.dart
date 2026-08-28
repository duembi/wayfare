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

    test(
      'kısmi kapsama, mesafe ağırlıklı -> rotada kat edilen mesafenin '
      'toplam ize oranı (nokta SAYISININ oranı DEĞİL)',
      () {
        final plan = buildPlan();
        final p0 = onRoutePoint(0);
        final p1 = onRoutePoint(0.4);
        const offRoutePoint2 = LatLng(latitude: 0.001, longitude: 0.008);
        final track = [
          TrackPoint(location: p0, timestamp: DateTime.now()),
          TrackPoint(location: p1, timestamp: DateTime.now()),
          TrackPoint(location: offRoutePoint, timestamp: DateTime.now()),
          TrackPoint(location: offRoutePoint2, timestamp: DateTime.now()),
        ];

        // Sadece p0->p1 bacağının İKİ UCU DA rotada — beklenen oran bu
        // bacağın GERÇEK uzunluğunun izin GERÇEK toplam uzunluğuna oranı,
        // "4 noktadan 2'si rotada -> 0.5" gibi kaba bir nokta oranı DEĞİL.
        final onRouteLegM = distanceMeters(p0, p1);
        final offRouteLeg1M = distanceMeters(p1, offRoutePoint);
        final offRouteLeg2M = distanceMeters(offRoutePoint, offRoutePoint2);
        final totalM = onRouteLegM + offRouteLeg1M + offRouteLeg2M;

        expect(
          onRouteFraction(plan, track),
          closeTo(onRouteLegM / totalM, 1e-9),
        );
      },
    );

    test(
      'uzun bir sapma boşluğu artık TEK bir nokta kadar değil, GERÇEK '
      'mesafesi kadar ağırlık taşır (nokta-bazlı hesaptan FARKLI sonuç)',
      () {
        final plan = buildPlan();
        // Rota başında birbirine çok yakın (mesafece ihmal edilebilir) 3
        // rotada nokta, ardından TEK ama UZUN bir rota-dışı bacak.
        final track = [
          TrackPoint(location: onRoutePoint(0), timestamp: DateTime.now()),
          TrackPoint(
            location: onRoutePoint(0.001),
            timestamp: DateTime.now(),
          ),
          TrackPoint(
            location: onRoutePoint(0.002),
            timestamp: DateTime.now(),
          ),
          TrackPoint(location: offRoutePoint, timestamp: DateTime.now()),
        ];

        // Nokta-bazlı eski hesap 3/4 = 0.75 verirdi — GERÇEK oran, son
        // (uzun) bacağın toplam mesafeye ağırlığı yüzünden çok daha düşük
        // olmalı.
        final fraction = onRouteFraction(plan, track);
        expect(fraction, lessThan(0.75));
      },
    );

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
