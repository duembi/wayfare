import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  // Ekvator boyunca, sadece boylamı değişen düz bir hat (bkz.
  // path_distance_test.dart'taki aynı gerekçe) — mesafeler elle
  // doğrulanabilir kalsın diye.
  const start = LatLng(latitude: 0, longitude: 0);
  const end = LatLng(latitude: 0, longitude: 0.002);
  final totalLengthM = distanceMeters(start, end); // ~222.64 m

  /// Boylam ekseninde `fraction` (0..1) oranında ilerlemiş bir nokta.
  LatLng pointAtFraction(double fraction) => LatLng(
    latitude: 0,
    longitude: start.longitude + (end.longitude - start.longitude) * fraction,
  );

  /// İki manevralı bir test planı: ilk manevra rotanın %40'ı, ikincisi
  /// kalan %60'ı — mesafeler `totalLengthM`'den TÜRETİLİYOR (elle
  /// yuvarlanmış sabitler değil) ki geometri ile manevra kümülatifleri
  /// birbiriyle tutarlı kalsın.
  RoutePlan buildPlan({bool withManeuvers = true}) {
    final maneuvers = withManeuvers
        ? [
            Maneuver(
              instruction: 'Sağa dönün',
              type: ManeuverType.right,
              distanceM: totalLengthM * 0.4,
              durationS: 60,
              streetName: 'Test Caddesi',
            ),
            Maneuver(
              instruction: 'Hedefe ulaştınız',
              type: ManeuverType.destination,
              distanceM: totalLengthM * 0.6,
              durationS: 90,
            ),
          ]
        : const <Maneuver>[];

    return RoutePlan(
      segments: [
        RouteSegment(
          polyline: const [start, end],
          distanceM: totalLengthM,
          durationS: 150,
          maneuvers: maneuvers,
        ),
      ],
      totalDistanceM: totalLengthM,
      totalDurationS: 150,
      elevationGainM: 12,
    );
  }

  final t0 = DateTime(2026);

  group('NavIdle', () {
    test('NavRequested -> NavPlanning', () {
      final result = reduce(const NavIdle(), const NavRequested());
      expect(result, isA<NavPlanning>());
    });

    test('StartNav(plan) -> NavActive, ilk manevrayla', () {
      final plan = buildPlan();
      final result = reduce(const NavIdle(), StartNav(plan));

      expect(result, isA<NavActive>());
      final active = result as NavActive;
      expect(active.plan, same(plan));
      expect(active.currentManeuverIndex, 0);
      expect(active.distanceToNextManeuverM, closeTo(totalLengthM * 0.4, 1e-6));
    });

    test('manevrasız plan -> distanceToNextManeuverM toplam mesafe', () {
      final plan = buildPlan(withManeuvers: false);
      final result = reduce(const NavIdle(), StartNav(plan)) as NavActive;

      expect(result.currentManeuverIndex, 0);
      expect(result.distanceToNextManeuverM, totalLengthM);
    });

    test('sıfır mesafeli, manevrasız plan -> doğrudan NavArrived', () {
      const emptyPlan = RoutePlan(
        segments: [],
        totalDistanceM: 0,
        totalDurationS: 0,
      );
      final result = reduce(const NavIdle(), const StartNav(emptyPlan));
      expect(result, isA<NavArrived>());
    });

    test('anlamsız olay (LocationTick) durumu değiştirmez', () {
      const idle = NavIdle();
      final result = reduce(idle, LocationTick(start, t0));
      expect(result, isA<NavIdle>());
    });
  });

  group('NavPlanning', () {
    test('StartNav(plan) -> NavActive', () {
      final plan = buildPlan();
      final result = reduce(const NavPlanning(), StartNav(plan));
      expect(result, isA<NavActive>());
    });

    test('NavCancelled -> NavIdle', () {
      final result = reduce(const NavPlanning(), const NavCancelled());
      expect(result, isA<NavIdle>());
    });
  });

  group('NavActive + LocationTick', () {
    test('manevra bitmeden önce: aynı indeks, mesafe yeniden hesaplanır', () {
      final plan = buildPlan();
      final active = NavActive(plan, 0, totalLengthM * 0.4);

      // %20'ye kadar ilerlemiş.
      final result = reduce(active, LocationTick(pointAtFraction(0.2), t0));

      expect(result, isA<NavActive>());
      final next = result as NavActive;
      expect(next.currentManeuverIndex, 0);
      expect(next.distanceToNextManeuverM, closeTo(totalLengthM * 0.2, 1));
    });

    test('manevra eşiğini geçince bir sonraki manevraya ilerler', () {
      final plan = buildPlan();
      final active = NavActive(plan, 0, 5);

      // İlk manevranın (%40) hemen ötesine geçildi.
      final tickPoint = pointAtFraction(0.41);
      final result = reduce(active, LocationTick(tickPoint, t0));

      expect(result, isA<NavActive>());
      final next = result as NavActive;
      expect(next.currentManeuverIndex, 1);
    });

    test('son manevra da tamamlanınca NavArrived, plan özetiyle', () {
      final plan = buildPlan();
      final active = NavActive(plan, 1, 5);

      final result = reduce(active, LocationTick(pointAtFraction(0.999), t0));

      expect(result, isA<NavArrived>());
      final arrived = result as NavArrived;
      expect(arrived.summary.distanceM, plan.totalDistanceM);
      expect(arrived.summary.durationS, plan.totalDurationS);
      expect(arrived.summary.elevationGainM, plan.elevationGainM);
    });

    test('manevrasız planda toplam mesafe eşiğin altına inince varır', () {
      final plan = buildPlan(withManeuvers: false);
      final active = NavActive(plan, 0, totalLengthM);

      final result = reduce(active, LocationTick(pointAtFraction(0.999), t0));
      expect(result, isA<NavArrived>());
    });

    test('rota dışına çıkınca NavOffRoute, plan/indeks korunarak', () {
      final plan = buildPlan();
      final active = NavActive(plan, 1, 10);

      // ~1113 m kuzeye kaymış bir konum.
      const farPoint = LatLng(latitude: 0.01, longitude: 0.001);
      final result = reduce(active, LocationTick(farPoint, t0));

      expect(result, isA<NavOffRoute>());
      final offRoute = result as NavOffRoute;
      expect(offRoute.plan, same(plan));
      expect(offRoute.currentManeuverIndex, 1);
      expect(offRoute.since, Duration.zero);
      expect(offRoute.lastTickAt, t0);
    });
  });

  group('NavActive + diğer olaylar', () {
    test("StartNav yeni bir planla NavActive'i baştan kurar", () {
      final oldPlan = buildPlan();
      final newPlan = buildPlan(withManeuvers: false);
      final active = NavActive(oldPlan, 1, 5);

      final result = reduce(active, StartNav(newPlan)) as NavActive;
      expect(result.plan, same(newPlan));
      expect(result.currentManeuverIndex, 0);
    });

    test('ManeuverReached bir sonraki manevraya zorla ilerler', () {
      final plan = buildPlan();
      final active = NavActive(plan, 0, 999);

      final result = reduce(active, const ManeuverReached()) as NavActive;
      expect(result.currentManeuverIndex, 1);
      expect(result.distanceToNextManeuverM, totalLengthM * 0.6);
    });

    test('ManeuverReached son manevrada NavArrived üretir', () {
      final plan = buildPlan();
      final active = NavActive(plan, 1, 999);

      final result = reduce(active, const ManeuverReached());
      expect(result, isA<NavArrived>());
    });

    test("DeviatedFromPath doğrudan NavOffRoute'a geçer", () {
      final plan = buildPlan();
      final active = NavActive(plan, 0, 50);

      final result = reduce(active, const DeviatedFromPath());
      expect(result, isA<NavOffRoute>());
      final offRoute = result as NavOffRoute;
      expect(offRoute.plan, same(plan));
      expect(offRoute.currentManeuverIndex, 0);
      expect(offRoute.since, Duration.zero);
      expect(offRoute.lastTickAt, isNull);
    });

    test("DestinationReached doğrudan NavArrived'a geçer", () {
      final plan = buildPlan();
      final active = NavActive(plan, 0, 999);

      final result = reduce(active, const DestinationReached());
      expect(result, isA<NavArrived>());
    });

    test('NavCancelled -> NavIdle', () {
      final plan = buildPlan();
      final active = NavActive(plan, 0, 999);

      final result = reduce(active, const NavCancelled());
      expect(result, isA<NavIdle>());
    });
  });

  group('NavOffRoute', () {
    test('rotaya geri dönülünce NavActive olarak yeniden kurulur', () {
      final plan = buildPlan();
      final offRoute = NavOffRoute(
        plan: plan,
        currentManeuverIndex: 1,
        since: const Duration(seconds: 3),
        lastTickAt: t0,
      );

      final onRoutePoint = pointAtFraction(0.5);
      final result = reduce(
        offRoute,
        LocationTick(onRoutePoint, t0.add(const Duration(seconds: 1))),
      );

      expect(result, isA<NavActive>());
      final active = result as NavActive;
      expect(active.plan, same(plan));
      expect(active.currentManeuverIndex, 1);
    });

    test(
      'hâlâ rota dışıysa süre birikir, eşiğin altındaysa OffRoute kalır',
      () {
        final plan = buildPlan();
        const farPoint = LatLng(latitude: 0.01, longitude: 0.001);
        final offRoute = NavOffRoute(
          plan: plan,
          currentManeuverIndex: 0,
          since: const Duration(seconds: 2),
          lastTickAt: t0,
        );

        final result = reduce(
          offRoute,
          LocationTick(farPoint, t0.add(const Duration(seconds: 3))),
        );

        expect(result, isA<NavOffRoute>());
        final next = result as NavOffRoute;
        expect(next.since, const Duration(seconds: 5));
        expect(next.lastTickAt, t0.add(const Duration(seconds: 3)));
      },
    );

    test("birikim eşiği (10 sn) aşınca NavRerouting'e geçer", () {
      final plan = buildPlan();
      const farPoint = LatLng(latitude: 0.01, longitude: 0.001);
      final offRoute = NavOffRoute(
        plan: plan,
        currentManeuverIndex: 0,
        since: const Duration(seconds: 8),
        lastTickAt: t0,
      );

      final result = reduce(
        offRoute,
        LocationTick(farPoint, t0.add(const Duration(seconds: 3))),
      );

      expect(result, isA<NavRerouting>());
      expect((result as NavRerouting).stale, same(plan));
    });

    test(
      'lastTickAt null iken ilk tick delta EKLEMEDEN zaman damgasını kaydeder',
      () {
        final plan = buildPlan();
        const farPoint = LatLng(latitude: 0.01, longitude: 0.001);
        final offRoute = NavOffRoute(
          plan: plan,
          currentManeuverIndex: 0,
          since: Duration.zero,
        );

        final result =
            reduce(offRoute, LocationTick(farPoint, t0)) as NavOffRoute;
        expect(result.since, Duration.zero);
        expect(result.lastTickAt, t0);
      },
    );

    test("DeviationPersisted anında NavRerouting'e zorlar", () {
      final plan = buildPlan();
      final offRoute = NavOffRoute(
        plan: plan,
        currentManeuverIndex: 0,
        since: Duration.zero,
      );

      final result = reduce(offRoute, const DeviationPersisted());
      expect(result, isA<NavRerouting>());
      expect((result as NavRerouting).stale, same(plan));
    });

    test('DestinationReached -> NavArrived', () {
      final plan = buildPlan();
      final offRoute = NavOffRoute(
        plan: plan,
        currentManeuverIndex: 0,
        since: Duration.zero,
      );

      final result = reduce(offRoute, const DestinationReached());
      expect(result, isA<NavArrived>());
    });

    test('NavCancelled -> NavIdle', () {
      final plan = buildPlan();
      final offRoute = NavOffRoute(
        plan: plan,
        currentManeuverIndex: 0,
        since: Duration.zero,
      );

      final result = reduce(offRoute, const NavCancelled());
      expect(result, isA<NavIdle>());
    });
  });

  group('NavRerouting', () {
    test('RouteRecalculated -> yeni plan ile NavActive', () {
      final stalePlan = buildPlan();
      final newPlan = buildPlan(withManeuvers: false);
      final rerouting = NavRerouting(stalePlan);

      final result = reduce(rerouting, RouteRecalculated(newPlan));
      expect(result, isA<NavActive>());
      expect((result as NavActive).plan, same(newPlan));
    });

    test('DestinationReached eski planın özetiyle NavArrived üretir', () {
      final stalePlan = buildPlan();
      final rerouting = NavRerouting(stalePlan);

      final result = reduce(rerouting, const DestinationReached());
      expect(result, isA<NavArrived>());
      expect(
        (result as NavArrived).summary.distanceM,
        stalePlan.totalDistanceM,
      );
    });

    test('NavCancelled -> NavIdle', () {
      final rerouting = NavRerouting(buildPlan());
      final result = reduce(rerouting, const NavCancelled());
      expect(result, isA<NavIdle>());
    });
  });

  group('NavArrived', () {
    test('NavCancelled -> NavIdle', () {
      const summary = NavCompletionSummary(distanceM: 100, durationS: 60);
      final result = reduce(const NavArrived(summary), const NavCancelled());
      expect(result, isA<NavIdle>());
    });

    test('NavRequested -> NavPlanning (yeni bir tur için)', () {
      const summary = NavCompletionSummary(distanceM: 100, durationS: 60);
      final result = reduce(const NavArrived(summary), const NavRequested());
      expect(result, isA<NavPlanning>());
    });

    test('StartNav -> NavActive (yeni bir tur için)', () {
      const summary = NavCompletionSummary(distanceM: 100, durationS: 60);
      final plan = buildPlan();
      final result = reduce(const NavArrived(summary), StartNav(plan));
      expect(result, isA<NavActive>());
    });

    test('anlamsız olay (LocationTick) durumu değiştirmez', () {
      const summary = NavCompletionSummary(distanceM: 100, durationS: 60);
      const arrived = NavArrived(summary);
      final result = reduce(arrived, LocationTick(start, t0));
      expect(result, isA<NavArrived>());
      expect((result as NavArrived).summary, same(summary));
    });
  });
}
