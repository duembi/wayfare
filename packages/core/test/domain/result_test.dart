import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  group('Result', () {
    test('Ok: isOk true, isErr false, valueOrNull dolu', () {
      const result = Ok<int, String>(42);

      expect(result.isOk, isTrue);
      expect(result.isErr, isFalse);
      expect(result.valueOrNull, 42);
      expect(result.failureOrNull, isNull);
    });

    test('Err: isErr true, isOk false, failureOrNull dolu', () {
      const result = Err<int, String>('boom');

      expect(result.isOk, isFalse);
      expect(result.isErr, isTrue);
      expect(result.valueOrNull, isNull);
      expect(result.failureOrNull, 'boom');
    });

    test('when: Ok dalını çağırır', () {
      const result = Ok<int, String>(1);

      final mapped = result.when(ok: (v) => v + 1, err: (_) => -1);

      expect(mapped, 2);
    });

    test('when: Err dalını çağırır', () {
      const result = Err<int, String>('fail');

      final mapped = result.when(ok: (v) => v + 1, err: (e) => e.length);

      expect(mapped, 4);
    });
  });
}
