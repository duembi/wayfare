import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

// `flutter_test_config.dart` en yakın olduğu dizindeki testlere uygulanır
// (bkz. flutter test'in dizin ağacında en yakın dosyayı arama davranışı) —
// bilerek SADECE bu dizine (şu an tek dosya: connectivity_banner_test.dart)
// konuldu, apps/mobile/test/'nin köküne DEĞİL.
//
// İKİ gerçek CI denemesiyle doğrulanan iki gerçek sorun:
// 1) Global (paket köküne) bir flutter_test_config.dart, TestWidgetsBinding'i
//    paketteki TÜM izolatlara zorluyor — gerçek ağ isteği yapan
//    sync_providers_test.dart gibi dosyaların HTTP isteklerini sessizce
//    400'e düşürüyor (bkz. CLAUDE.md/commit geçmişi — bir regresyon olarak
//    bulunup geri alındı).
// 2) `setUpAll()` içinden defaultTestTimeout ayarlamak İŞE YARAMIYOR —
//    testWidgets() çağrıları `main()` çalışırken (kayıt aşamasında,
//    setUpAll'dan ÖNCE) zaten kayıtlı varsayılan timeout'u kullanıyor;
//    gerçek bir CI çalışmasıyla doğrulandı (aynı 10dk hang tekrarladı).
//    Tek güvenilir yol: flutter_test_config.dart'ın testExecutable'ı,
//    main() çalışmadan (yani kayıttan) ÖNCE devreye giriyor.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  if (binding is AutomatedTestWidgetsFlutterBinding) {
    binding.defaultTestTimeout = const Timeout(Duration(seconds: 30));
  }
  await testMain();
}
