import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_helpers.dart';

/// A'dan Z'ye Yolculuk 3 — Yayınlanmış bir rotanın keşfi + sosyal etkileşim.
///
/// GERÇEK yerel Supabase'e karşı, İKİ AYRI gerçek kullanıcıyla: A bir rota
/// çizip yayınlar (Yolculuk 2'nin `createAndPublishRoute` yardımcısı), B
/// (TAMAMEN farklı bir hesapla) o rotayı keşif ekranında GERÇEKTEN bulur
/// (`discover_routes` RPC'si, gerçek konum yakınlığı — A/B ile AYNI pilot
/// bölgede), yıldızlar ve yorum yapar — `discover_routes`/`star_count`/
/// `route_comments`'in uçtan uca GERÇEK zinciri. Bu, mobilde yayınlama
/// eylemi eklenmeden önce HİÇ test edilememiş bir senaryoydu (bkz.
/// route_creation_publish_journey_test.dart'ın doc'u).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'A bir rota yayınlar → B onu keşfeder, yıldızlar, yorum yapar → '
    "GERÇEK Supabase'te star_count/yorum sayısı artar",
    (tester) async {
      // --- Kullanıcı A: rota oluştur + yayınla ---
      final containerA = await pumpRealApp(tester);
      await signUpAndReachHome(
        tester,
        email: uniqueEmail('discover-a'),
        password: testPassword,
      );
      final routeId = await createAndPublishRoute(tester, containerA);

      final publishedRow = await Supabase.instance.client
          .from('routes')
          .select('status')
          .eq('id', routeId)
          .single();
      expect(publishedRow['status'], 'published');

      // --- Kullanıcı B: TAMAMEN ayrı bir hesap, keşfet + etkileşim ---
      await pumpRealApp(tester);
      await signUpAndReachHome(
        tester,
        email: uniqueEmail('discover-b'),
        password: testPassword,
      );

      await tester.tap(find.byTooltip('Keşfet'));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(
        find.text('Adsız rota'),
        findsWidgets,
        reason:
            "A'nın yayınladığı rota B'nin keşif listesinde GERÇEKTEN "
            "görünmeli (discover_routes RPC'si, gerçek konum yakınlığı)",
      );
      await tester.tap(find.text('Adsız rota').first);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Yıldızla — optimistic UI + gerçek bir INSERT (route_stars).
      await tester.tap(find.byIcon(Icons.star_border));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.byIcon(Icons.star), findsOneWidget);

      // Yorum yap — gerçek bir INSERT (route_comments).
      await tester.enterText(find.byType(TextField).last, 'harika rota!');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.text('harika rota!'), findsOneWidget);

      // Nihai gerçek: UI'dan BAĞIMSIZ, doğrudan Supabase'e karşı.
      final finalRow = await Supabase.instance.client
          .from('routes')
          .select('star_count, comment_count')
          .eq('id', routeId)
          .single();
      expect(finalRow['star_count'], 1);
      expect(finalRow['comment_count'], 1);

      final comments = await Supabase.instance.client
          .from('route_comments')
          .select('body')
          .eq('route_id', routeId);
      expect(comments.map((c) => c['body']), contains('harika rota!'));
    },
  );
}
