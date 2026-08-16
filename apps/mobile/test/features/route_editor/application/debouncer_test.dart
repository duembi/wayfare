import 'package:flutter_test/flutter_test.dart';
import 'package:routes/features/route_editor/application/debouncer.dart';

void main() {
  test('sessizlik sonunda çalışır', () async {
    final debouncer = Debouncer(const Duration(milliseconds: 20));
    var callCount = 0;

    debouncer(() => callCount++);
    expect(callCount, 0, reason: 'delay dolmadan çalışmamalı');

    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(callCount, 1);

    debouncer.dispose();
  });

  test('ardışık çağrılar sadece SONUNCUSUNU çalıştırır', () async {
    final debouncer = Debouncer(const Duration(milliseconds: 20));
    final calls = <int>[];

    for (var i = 0; i < 5; i++) {
      debouncer(() => calls.add(i));
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(calls, [4]);

    debouncer.dispose();
  });

  test('cancel bekleyen çağrıyı iptal eder', () async {
    final debouncer = Debouncer(const Duration(milliseconds: 20));
    var callCount = 0;

    debouncer(() => callCount++);
    debouncer.cancel();

    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(callCount, 0);
  });
}
