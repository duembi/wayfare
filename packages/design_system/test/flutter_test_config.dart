import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

// bkz. apps/mobile/test/flutter_test_config.dart doc'u — aynı gerekçe, tüm
// flutter test kullanan workspace paketlerinde tutarlı bir güvenlik ağı
// için.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  if (binding is AutomatedTestWidgetsFlutterBinding) {
    binding.defaultTestTimeout = const Timeout(Duration(seconds: 30));
  }
  await testMain();
}
