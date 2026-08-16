import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  group('LatLng', () {
    test('aynı koordinatlar eşit sayılır', () {
      const a = LatLng(latitude: 41, longitude: 29);
      const b = LatLng(latitude: 41, longitude: 29);

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('farklı koordinatlar eşit değildir', () {
      const a = LatLng(latitude: 41, longitude: 29);
      const b = LatLng(latitude: 40, longitude: 29);

      expect(a, isNot(equals(b)));
    });
  });
}
