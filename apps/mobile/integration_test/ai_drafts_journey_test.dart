import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_helpers.dart';

/// A'dan Z'ye Yolculuk 5 — AI taslaklarının moderasyonu.
///
/// GERÇEK yerel Supabase + GERÇEK yerel Valhalla'ya karşı: gerçek bir AI
/// taslak rota `poi-ingest`+`ai-route-draft` Edge Function'larıyla
/// üretilir (`seedAiDraftRoute`), bir kullanıcı moderatöre yükseltilir,
/// kendi profilinden AI taslakları ekranını açıp taslağı GERÇEKTEN
/// yayınlar — `routes_select_ai_draft_moderator`/`routes_update_ai_draft_
/// moderator` RLS'inin (0021_ai_draft_moderation.sql) uçtan uca zinciri.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'gerçek bir AI taslağı üretilir → moderatör onaylar → GERÇEK '
    "Supabase'te status published olur",
    (tester) async {
      final container = await pumpRealApp(tester);
      await seedAiDraftRoute();

      await signUpAndReachHome(
        tester,
        email: uniqueEmail('ai-drafts'),
        password: testPassword,
      );
      final userId = container.read(authPortProvider).currentUser?.id;
      expect(userId, isNotNull);
      await promoteToModerator(userId!);

      await tester.tap(find.byTooltip('Profilim'));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.byIcon(Icons.auto_awesome_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(
        find.text('İncelenecek AI taslağı yok'),
        findsNothing,
        reason:
            "seedAiDraftRoute'un ürettiği GERÇEK taslak(lar) listede "
            'görünmeli',
      );

      final approveButtons = find.text('Yayınla');
      expect(approveButtons, findsWidgets);
      await tester.tap(approveButtons.first);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Nihai gerçek: UI'dan BAĞIMSIZ, doğrudan Supabase'e karşı — EN AZ
      // bir AI taslağı gerçekten published oldu.
      final publishedAiRoutes = await Supabase.instance.client
          .from('routes')
          .select('id')
          .eq('source', 'ai')
          .eq('status', 'published');
      expect(publishedAiRoutes, isNotEmpty);
    },
  );
}
