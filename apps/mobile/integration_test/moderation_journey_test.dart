import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_helpers.dart';

/// A'dan Z'ye Yolculuk 4 — Rapor et → moderatör inceler → işlem alır.
///
/// GERÇEK yerel Supabase'e karşı: A bir rota yayınlar, B onu rapor eder
/// (`reports` tablosuna GERÇEK bir INSERT), B GERÇEKTEN moderatöre
/// yükseltilir (`profiles.role`, SADECE `service_role` ile mümkün —
/// bkz. `promoteToModerator`'ın doc'u), B kendi moderasyon kuyruğunu açıp
/// raporu GERÇEKTEN "işlem alındı" olarak işaretler.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'A rota yayınlar → B rapor eder → B moderatör olur → raporu '
    "işleme alır — GERÇEK Supabase'te reports.status değişir",
    (tester) async {
      // --- A: rota oluştur + yayınla ---
      final containerA = await pumpRealApp(tester);
      await signUpAndReachHome(
        tester,
        email: uniqueEmail('mod-a'),
        password: testPassword,
      );
      final routeId = await createAndPublishRoute(tester, containerA);
      final creatorAId = containerA.read(authPortProvider).currentUser?.id;
      expect(creatorAId, isNotNull);

      // --- B: keşfet + rapor et ---
      final containerB = await pumpRealApp(tester);
      await signUpAndReachHome(
        tester,
        email: uniqueEmail('mod-b'),
        password: testPassword,
      );
      final userBId = containerB.read(authPortProvider).currentUser?.id;
      expect(userBId, isNotNull);

      await tester.tap(find.byTooltip('Keşfet'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      await tester.tap(find.text('Adsız rota').first);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // `PopupMenuButton`'ın varsayılan ikonu platforma göre uyarlanıyor
      // (`Icons.adaptive.more`) — iOS'ta yatay üç nokta (`more_horiz`),
      // Android'de dikey (`more_vert`). Private `_MenuAction` tipi bu
      // dosyadan erişilemediği için `find.byType` kullanılamıyor.
      await tester.tap(find.byIcon(Icons.adaptive.more));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rapor et'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).last,
        'Uygunsuz içerik test raporu',
      );
      await tester.tap(find.text('Gönder'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.text('Rapor gönderildi'), findsOneWidget);

      // --- B moderatöre yükseltilir, kendi moderasyon kuyruğunu açar ---
      await promoteToModerator(userBId!);

      // RouteDetail → Discovery → Map, iki ayrı geri dönüş.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Profilim'));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Yerelde bu dosyanın ÖNCEKİ deneme çalıştırmalarından kalıntı
      // raporlar birikmiş olabilir (AYNI metinle) — `.first` kullanmak
      // güvenli, nihai gerçek aşağıda `routeId`'ye göre TEK bir satırı
      // hedefleyen DOĞRUDAN bir Supabase sorgusuyla doğrulanıyor.
      expect(find.text('Uygunsuz içerik test raporu'), findsWidgets);
      await tester.tap(find.text('İşlem alındı işaretle').first);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Nihai gerçek: UI'dan BAĞIMSIZ, doğrudan Supabase'e karşı.
      final reportRow = await Supabase.instance.client
          .from('reports')
          .select('status')
          .eq('target_id', routeId)
          .single();
      expect(reportRow['status'], 'actioned');

      // --- Moderatör admin aracı (backlog: "Moderatör atama/kaldırma
      // için bir admin aracı yok") — B (moderatör) A'nın profiline
      // gidip A'yı GERÇEKTEN moderatöre yükseltir/geri alır. ---
      // Moderasyon → Profil → Harita, iki ayrı geri dönüş.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Keşfet'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      await tester.tap(find.text('Adsız rota').first);
      await tester.pumpAndSettle(const Duration(seconds: 2));
      await tester.tap(find.textContaining('@'));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.text('Moderatör yap'), findsOneWidget);
      await tester.tap(find.text('Moderatör yap'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.text('Moderatörlükten çıkar'), findsOneWidget);

      final promotedRow = await Supabase.instance.client
          .from('profiles')
          .select('role')
          .eq('id', creatorAId!)
          .single();
      expect(promotedRow['role'], 'moderator');

      await tester.tap(find.text('Moderatörlükten çıkar'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.text('Moderatör yap'), findsOneWidget);

      final demotedRow = await Supabase.instance.client
          .from('profiles')
          .select('role')
          .eq('id', creatorAId)
          .single();
      expect(demotedRow['role'], 'user');
    },
  );
}
