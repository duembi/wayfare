import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  // Ekvator boyunca (enlem sabit 0), sadece boylamı değişen düz bir hat —
  // bu şekilde yerel düzlemsel projeksiyonun boylam ölçeği
  // (`cos(referans enlem)`) tam 1 olur ve mesafeler elle doğrulanabilir:
  // ekvatorda 1 derece boylam ≈ 111.32 km (bkz. geo_test.dart'taki aynı
  // sabit).
  const start = LatLng(latitude: 0, longitude: 0);
  const mid = LatLng(latitude: 0, longitude: 0.001);
  const end = LatLng(latitude: 0, longitude: 0.002);
  final polyline = [start, mid, end];
  final segmentLengthM = distanceMeters(start, mid); // ~111.32 m

  group('closestPointOnPath', () {
    test('tam olarak yol üzerindeyken mesafe ~0, ilerleme doğru', () {
      final result = closestPointOnPath(
        const LatLng(latitude: 0, longitude: 0.0005),
        polyline,
      );

      expect(result.distanceM, closeTo(0, 0.5));
      expect(result.progressAlongRouteM, closeTo(segmentLengthM / 2, 1));
    });

    test('hafif rota dışı (yaklaşık 11 m) doğru mesafe verir', () {
      // Enlemi 0.0001 derece kaydır (ekvatorda ~11.13 m) — boylam
      // konumunu (dolayısıyla ilerlemeyi) DEĞİŞTİRMEMELİ, çünkü hat tam
      // enlem-sabit doğrultuda.
      final result = closestPointOnPath(
        const LatLng(latitude: 0.0001, longitude: 0.0005),
        polyline,
      );

      expect(result.distanceM, closeTo(11.13, 0.5));
      expect(result.progressAlongRouteM, closeTo(segmentLengthM / 2, 1));
    });

    test('uzak rota dışı (yaklaşık 1113 m) eşiği açıkça aşar', () {
      final result = closestPointOnPath(
        const LatLng(latitude: 0.01, longitude: 0.0005),
        polyline,
      );

      expect(result.distanceM, greaterThan(kOffRoutePedestrianThresholdM));
      expect(result.distanceM, closeTo(1113, 5));
    });

    test(
      'tam bir köşe (vertex) noktasında mesafe 0, ilerleme köşeye kadar',
      () {
        final result = closestPointOnPath(mid, polyline);

        expect(result.distanceM, closeTo(0, 0.5));
        expect(result.progressAlongRouteM, closeTo(segmentLengthM, 1));
      },
    );

    test(
      'çoklu çizginin BAŞLANGICININ ötesindeki nokta ilk köşeye kenetlenir',
      () {
        const beyondStart = LatLng(latitude: 0, longitude: -0.001);
        final result = closestPointOnPath(beyondStart, polyline);

        expect(result.distanceM, closeTo(segmentLengthM, 1));
        expect(result.progressAlongRouteM, closeTo(0, 0.5));
      },
    );

    test('çoklu çizginin SONUNUN ötesindeki nokta son köşeye kenetlenir', () {
      const beyondEnd = LatLng(latitude: 0, longitude: 0.003);
      final result = closestPointOnPath(beyondEnd, polyline);

      final totalLengthM =
          distanceMeters(start, mid) + distanceMeters(mid, end);
      expect(result.distanceM, closeTo(segmentLengthM, 1));
      expect(result.progressAlongRouteM, closeTo(totalLengthM, 1));
    });

    test('boş çoklu çizgi için sonsuz mesafe, sıfır ilerleme döner', () {
      final result = closestPointOnPath(start, const []);

      expect(result.distanceM, double.infinity);
      expect(result.progressAlongRouteM, 0);
    });

    test('tek köşeli çoklu çizgi için düz mesafe döner', () {
      final result = closestPointOnPath(mid, [start]);

      expect(result.distanceM, closeTo(distanceMeters(mid, start), 0.5));
      expect(result.progressAlongRouteM, 0);
    });
  });

  group('isOffRoute', () {
    test('eşik altındaki sapma rota dışı SAYILMAZ', () {
      final onRoute = isOffRoute(
        const LatLng(latitude: 0.0001, longitude: 0.0005),
        polyline,
      );
      expect(onRoute, isFalse);
    });

    test('eşiği aşan sapma rota dışı SAYILIR', () {
      final offRoute = isOffRoute(
        const LatLng(latitude: 0.01, longitude: 0.0005),
        polyline,
      );
      expect(offRoute, isTrue);
    });

    test('özel eşik parametresi kullanılabilir', () {
      // ~11 m'lik sapma, varsayılan 25 m eşiğinde rota içi ama 5 m gibi
      // dar bir eşikte rota dışı sayılmalı.
      final result = isOffRoute(
        const LatLng(latitude: 0.0001, longitude: 0.0005),
        polyline,
        thresholdM: 5,
      );
      expect(result, isTrue);
    });
  });
}
