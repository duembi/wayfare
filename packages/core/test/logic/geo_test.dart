import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('aynı nokta 0 mesafe verir', () {
    const point = LatLng(latitude: 40.98, longitude: 29.02);
    expect(distanceMeters(point, point), 0);
  });

  test('1 derece enlem ~111.32km verir (iyi bilinen yaklaşım)', () {
    const a = LatLng(latitude: 0, longitude: 0);
    const b = LatLng(latitude: 1, longitude: 0);
    expect(distanceMeters(a, b), closeTo(111320, 200));
  });

  test('ekvatorda 1 derece boylam ~111.32km verir', () {
    const a = LatLng(latitude: 0, longitude: 0);
    const b = LatLng(latitude: 0, longitude: 1);
    expect(distanceMeters(a, b), closeTo(111320, 200));
  });

  test('mesafe simetriktir', () {
    const a = LatLng(latitude: 40.98, longitude: 29.02);
    const b = LatLng(latitude: 41.04, longitude: 29);
    expect(distanceMeters(a, b), distanceMeters(b, a));
  });
}
