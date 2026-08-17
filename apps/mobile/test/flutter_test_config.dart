import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

// `flutter test`'in kendi widget test binding'i
// (AutomatedTestWidgetsFlutterBinding) 10 dakikalık AYRI bir varsayılan
// timeout'a sahip — package:test'in
// `--timeout` CLI bayrağından TAMAMEN bağımsız (gerçek bir CI çalışmasıyla
// doğrulandı: `--timeout=30s` geçmemize rağmen aynı hang aynen sürdü,
// çünkü o bayrak bu binding'in timeout'unu KAPSAMIYOR). Gerçek bir CI
// çalışmasında (gh run 32026227891) connectivity_banner_test.dart'taki bir
// test tam olarak bu 10 dakikalık varsayılanla sessizce askıda kaldı — kök
// neden henüz bulunamadı. Bunu burada 30s'ye indirmek gerçek bir hang'i
// CI'de dakikalar yerine saniyeler içinde yakalanabilir hale getiriyor.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  if (binding is AutomatedTestWidgetsFlutterBinding) {
    binding.defaultTestTimeout = const Timeout(Duration(seconds: 30));
  }
  await testMain();
}
