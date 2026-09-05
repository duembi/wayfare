import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'test_helpers.dart';

/// A'dan Z'ye Yolculuk 1 — Kimlik doğrulama + ana ekrana ulaşma.
///
/// Gerçek bir simulator/cihazda, gerçek yerel Supabase'e (GoTrue) karşı:
/// kayıt ol → konum izni ver → harita ekranındaki tüm ana giriş
/// noktalarının (rota çiz, keşfet, akış, profilim) gerçekten göründüğünü
/// doğrular. `infra/supabase` (`supabase start`) ve simulator'da konum
/// izninin `xcrun simctl privacy ... grant location` ile önceden verilmiş
/// olması gerekir.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('kayıt ol → konum izni → harita ekranı ana giriş noktaları', (
    tester,
  ) async {
    await pumpRealApp(tester);

    // Başlangıçta oturum yok — sign-in ekranındayız.
    expect(find.text('Giriş yap'), findsWidgets);

    await signUpAndReachHome(
      tester,
      email: uniqueEmail('auth-home'),
      password: testPassword,
    );

    // Redirect guard bizi '/'e (MapScreen) getirmiş olmalı.
    expect(find.byTooltip('Beni ortala'), findsOneWidget);
    expect(find.byTooltip('Rota çiz'), findsOneWidget);
    expect(find.byTooltip('Keşfet'), findsOneWidget);
    expect(find.byTooltip('Akış'), findsOneWidget);
    expect(find.byTooltip('Profilim'), findsOneWidget);
  });

  testWidgets('yanlış şifreyle giriş denemesi hata mesajı gösterir', (
    tester,
  ) async {
    await pumpRealApp(tester);

    final email = uniqueEmail('bad-login');
    // Önce gerçek bir hesap açalım (var olmayan bir hesapla "kullanıcı
    // yok" hatası yerine, GERÇEK "yanlış şifre" senaryosunu test edelim).
    await tester.tap(find.text('Hesabın yok mu? Kayıt ol'));
    await tester.pumpAndSettle();
    var fields = find.byType(TextField);
    await tester.enterText(fields.at(0), email);
    await tester.enterText(fields.at(1), testPassword);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Kayıt ol'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // Oturumu kapatıp aynı hesaba YANLIŞ şifreyle giriş dene.
    await pumpRealApp(tester);
    expect(find.text('Giriş yap'), findsWidgets);
    fields = find.byType(TextField);
    await tester.enterText(fields.at(0), email);
    await tester.enterText(fields.at(1), 'YanlisSifre999!');
    // "Giriş yap" hem AppBar başlığında hem buton etiketinde AYNI metin —
    // `ElevatedButton` tipiyle SADECE gerçek butonu hedefliyoruz (bkz.
    // `signInAndReachHome`'un AYNI gerekçeli notu).
    await tester.tap(find.widgetWithText(ElevatedButton, 'Giriş yap'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // Sign-in ekranında kalmalı (yönlendirilmemeli) VE somut bir hata
    // mesajı göstermeli — sadece "hâlâ 2 TextField var" demek submit'in
    // hiç TETİKLENMEMİŞ olma ihtimalini ELEMİYOR, gerçek bir GERÇEK
    // "E-posta veya şifre hatalı." hata metni ARANMALI.
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
  });
}
