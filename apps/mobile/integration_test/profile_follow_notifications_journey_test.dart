import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:routes/app/supabase_providers.dart';

import 'test_helpers.dart';

/// A'dan Z'ye Yolculuk 6 — Profil düzenleme + takip + bildirim.
///
/// GERÇEK yerel Supabase'e karşı: A kendi görünen adını değiştirir
/// (GERÇEK bir `profiles` UPDATE'i), rota yayınlar; B onu keşfeder,
/// rota sahibinin profiline geçip GERÇEKTEN takip eder (`follows`
/// tablosuna INSERT), bu da GERÇEK bir "yeni takipçi" bildirimi üretir
/// (`notifications`, `0015_notifications.sql`'in trigger'ı) — A kendi
/// hesabına GERİ dönüp (gerçek bir sign-in, yeni bir kayıt DEĞİL) kendi
/// bildirim kutusunda GÖRÜR.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'A adını değiştirir + rota yayınlar → B keşfeder, profiline gidip '
    "takip eder → A'nın bildirim kutusunda GERÇEK bir bildirim görünür",
    (tester) async {
      // --- A: adını değiştir, rota oluştur + yayınla ---
      final containerA = await pumpRealApp(tester);
      final emailA = uniqueEmail('follow-a');
      await signUpAndReachHome(tester, email: emailA, password: testPassword);
      final userAId = containerA.read(authPortProvider).currentUser?.id;
      expect(userAId, isNotNull);

      await tester.tap(find.byTooltip('Profilim'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.byIcon(Icons.edit), findsOneWidget);
      await tester.tap(find.byIcon(Icons.edit));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Test Kullanıcı A');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.text('Test Kullanıcı A'), findsWidgets);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      await createAndPublishRoute(tester, containerA);

      // --- B: keşfet, A'nın profiline git, takip et ---
      await pumpRealApp(tester);
      await signUpAndReachHome(
        tester,
        email: uniqueEmail('follow-b'),
        password: testPassword,
      );

      await tester.tap(find.byTooltip('Keşfet'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      await tester.tap(find.text('Adsız rota').first);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // `route_detail_screen.dart`'taki "@..." linki `creatorUsername`
      // gösteriyor (görünen ad DEĞİL — A'nın gerçek `username`'i
      // otomatik üretildi, bilinmiyor), o yüzden içeriğe göre değil
      // "@" ile başlayan TEK metne göre buluyoruz.
      final usernameLink = find.textContaining('@');
      expect(usernameLink, findsOneWidget);
      await tester.tap(usernameLink);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.text('Takip et'), findsOneWidget);
      await tester.tap(find.text('Takip et'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.text('Takibi bırak'), findsOneWidget);
      expect(find.text('1 takipçi'), findsOneWidget);

      // Takipçi LİSTESİ ekranı — backlog: "Faz 4, Sprint 4.1 — takipçi/
      // takip edilen LİSTESİ ekranı yok" — B kendisini A'nın takipçi
      // listesinde GERÇEKTEN görmeli.
      await tester.tap(find.text('1 takipçi'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.text('Henüz takipçi yok'), findsNothing);
      expect(find.byType(ListTile), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // Nihai gerçek (takip): UI zaten "1 takipçi"/"Takibi bırak" ile
      // doğruladı — `follows` tablosunun `service_role`'e GRANT'i yok
      // (`0010_follows.sql`, kasıtlı — SADECE `authenticated`/`anon`),
      // bu yüzden burada AYRICA bir admin sorgusu YAPILMIYOR.
      //
      // Nihai gerçek (bildirim): UI'dan BAĞIMSIZ, RLS'i bypass eden bir
      // istemciyle (`notifications`, `0015_notifications.sql`'in AKSİNE
      // `service_role`'e GRANT edilmiş) — B'nin oturumu
      // `notifications_select_own` yüzünden A'nın bildirimini HİÇ göremez.
      final admin = serviceRoleClient();
      final notificationRow = await admin
          .from('notifications')
          .select('type, actor_id')
          .eq('user_id', userAId!)
          .eq('type', 'new_follower')
          .maybeSingle();
      expect(
        notificationRow,
        isNotNull,
        reason:
            "B'nin takip etmesi A için GERÇEK bir new_follower "
            'bildirimi üretmeliydi',
      );
      await admin.dispose();

      // --- A: kendi hesabına GERİ dön (gerçek sign-in), bildirim kutusu ---
      await pumpRealApp(tester);
      await signInAndReachHome(tester, email: emailA, password: testPassword);

      await tester.tap(find.byTooltip('Profilim'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      await tester.tap(find.byTooltip('Bildirimler'));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.text('Henüz bildirimin yok'), findsNothing);
    },
  );
}
