// `valhalla` etiketi: CI bu testleri ATLAR (bkz. .github/workflows/ci.yml) —
// gerçek Türkiye OSM grafiğini derlemek ~30 dakika sürüyor (Ç4'te ölçüldü),
// her push'ta bunu beklemek pratik değil. Sadece yerel `melos test`'te
// çalışır, gerçek Valhalla ayaktayken.
@Tags(['valhalla'])
library;

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

// `infra/docker-compose.yml` altında yerel bir Valhalla çalışıyor olmalı
// (`docker compose up -d valhalla`) — bu testler gerçek HTTP çağrıları
// yapar, mock değil. Ç4'te gerçek bir Kadıköy→Beşiktaş isteğiyle doğrulanan
// aynı instance.
const _baseUrl = 'http://127.0.0.1:8002';

void main() {
  late ValhallaRoutingAdapter adapter;

  setUp(() {
    adapter = ValhallaRoutingAdapter(Dio(BaseOptions(baseUrl: _baseUrl)));
  });

  test("2den az waypoint ile Valhalla'ya hiç gitmeden reddeder", () async {
    final result = await adapter.route(
      waypoints: const [
        Waypoint(id: 'a', location: LatLng(latitude: 0, longitude: 0)),
      ],
      mode: TravelMode.walk,
    );

    expect(result.failureOrNull, isA<InvalidWaypoints>());
  });

  test('gerçek Kadıköy -> Beşiktaş yürüyüş rotası hesaplar', () async {
    const kadikoy = Waypoint(
      id: 'start',
      location: LatLng(latitude: 40.9838, longitude: 29.0297),
    );
    const besiktas = Waypoint(
      id: 'end',
      location: LatLng(latitude: 41.0430, longitude: 29.0061),
    );

    final result = await adapter.route(
      waypoints: const [kadikoy, besiktas],
      mode: TravelMode.walk,
    );

    final plan = result.valueOrNull;
    expect(plan, isNotNull);
    expect(plan!.segments, hasLength(1));
    expect(plan.totalDistanceM, greaterThan(1000));
    expect(plan.totalDurationS, greaterThan(0));
    expect(plan.fullPolyline.length, greaterThan(1));
    // İlk/son nokta istenen koordinatlara yakın olmalı (yola oturtma birkaç
    // metre kayabilir).
    expect(plan.fullPolyline.first.latitude, closeTo(40.9838, 0.01));
    expect(plan.fullPolyline.last.latitude, closeTo(41.0430, 0.01));
    // Lokal Valhalla tile setinde yükseklik verisi yok (gerçek istekle
    // doğrulandı, bkz. ValhallaRoutingAdapter._elevationGain doc'u) — bu
    // yüzden `null` bekleniyor, sahte bir sayı değil.
    expect(plan.elevationGainM, isNull);
  });

  test('3 waypoint ile ara noktalardan geçen 2 segment döner', () async {
    const a = Waypoint(
      id: 'a',
      location: LatLng(latitude: 40.9838, longitude: 29.0297),
    );
    const b = Waypoint(
      id: 'b',
      location: LatLng(latitude: 40.9950, longitude: 29.0250),
    );
    const c = Waypoint(
      id: 'c',
      location: LatLng(latitude: 41.0430, longitude: 29.0061),
    );

    final result = await adapter.route(
      waypoints: const [a, b, c],
      mode: TravelMode.walk,
    );

    final plan = result.valueOrNull;
    expect(plan, isNotNull);
    expect(plan!.segments, hasLength(2));
  });

  test(
    'bisiklet ve scooter modları farklı costing ile gerçek rota döner',
    () async {
      const a = Waypoint(
        id: 'a',
        location: LatLng(latitude: 40.9838, longitude: 29.0297),
      );
      const b = Waypoint(
        id: 'b',
        location: LatLng(latitude: 41.0430, longitude: 29.0061),
      );

      final bikeResult = await adapter.route(
        waypoints: const [a, b],
        mode: TravelMode.bike,
      );
      final scooterResult = await adapter.route(
        waypoints: const [a, b],
        mode: TravelMode.scooter,
      );

      expect(bikeResult.isOk, isTrue);
      expect(scooterResult.isOk, isTrue);
    },
  );

  test('ulaşılamaz konumlar için NoRouteFound döner', () async {
    // Herhangi bir tile setinde yol ağı olmayan açık okyanus koordinatı
    // (Gine Körfezi) — gerçek istekle doğrulandı: Valhalla burada HTTP 400
    // + "No suitable edges near location" döner.
    const middleOfOcean = Waypoint(
      id: 'ocean-a',
      location: LatLng(latitude: 0, longitude: 0),
    );
    const middleOfOcean2 = Waypoint(
      id: 'ocean-b',
      location: LatLng(latitude: 0.01, longitude: 0.01),
    );

    final result = await adapter.route(
      waypoints: const [middleOfOcean, middleOfOcean2],
      mode: TravelMode.walk,
    );

    expect(result.failureOrNull, isA<NoRouteFound>());
  });

  test('Valhalla ayakta değilken RoutingNetworkUnavailable döner', () async {
    final unreachableAdapter = ValhallaRoutingAdapter(
      Dio(
        BaseOptions(
          baseUrl: 'http://127.0.0.1:1',
          connectTimeout: const Duration(seconds: 2),
        ),
      ),
    );

    const a = Waypoint(
      id: 'a',
      location: LatLng(latitude: 40.9838, longitude: 29.0297),
    );
    const b = Waypoint(
      id: 'b',
      location: LatLng(latitude: 41.0430, longitude: 29.0061),
    );

    final result = await unreachableAdapter.route(
      waypoints: const [a, b],
      mode: TravelMode.walk,
    );

    expect(result.failureOrNull, isA<RoutingNetworkUnavailable>());
  });
}
