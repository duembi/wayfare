import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:routes/features/route_editor/application/route_editor_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_helpers.dart';

/// A'dan Z'ye Yolculuk 2 — Rota oluşturma → senkron → yayınlama.
///
/// GERÇEK yerel Supabase + GERÇEK yerel Valhalla'ya karşı: bir kullanıcı
/// rota çizer (waypoint ekleme `RouteEditorController.addWaypoint` ile
/// DOĞRUDAN — bkz. `pumpRealApp`'ın doc'u, MapLibre'nin native platform
/// view'ına piksel-hassas dokunmak yerine), taslak gerçekten Drift'e
/// kaydedilip gerçek Supabase'e senkronize olur (`status: 'draft'`),
/// profilinde "Taslak" rozetiyle görünür, detay ekranından "Yayınla"ya
/// dokununca GERÇEK bir PATCH ile `status: 'published'` olur — bu
/// projenin daha önce HİÇ test edilmemiş, bu oturumda keşfedilen bir
/// eksikliğinin (mobilde yayınlama eylemi yoktu) regresyon testi.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'rota çiz → senkronla → profilde taslak olarak gör → yayınla → '
    'status gerçekten published olur',
    (tester) async {
      final container = await pumpRealApp(tester);
      await signUpAndReachHome(
        tester,
        email: uniqueEmail('route-publish'),
        password: testPassword,
      );

      // Harita ekranı — "Rota çiz" tooltip'ine dokun.
      await tester.tap(find.byTooltip('Rota çiz'));
      await tester.pumpAndSettle();

      // Ankara/Çankaya içinde iki GERÇEK nokta — Valhalla'nın gerçek
      // Türkiye grafiğine karşı gerçek bir yürüyüş rotası dönmesi
      // beklenir (Faz 5'in pilot bbox'ıyla AYNI bölge).
      final editor = container.read(routeEditorControllerProvider.notifier);
      await editor.initialLoad;
      editor
        ..addWaypoint(const LatLng(latitude: 39.925, longitude: 32.837))
        ..addWaypoint(const LatLng(latitude: 39.928, longitude: 32.840));

      // Debounce (500ms) + Valhalla isteği + Drift kaydı + outbox
      // senkronu — gerçek ağ/DB çağrıları, cömert bir bekleme.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      final draftId = editor.draftId;

      // GERÇEK Supabase'e karşı: satır gerçekten `status: 'draft'` olarak
      // senkronize olmuş mu — UI'dan BAĞIMSIZ, doğrudan doğrulama.
      final syncedRow = await Supabase.instance.client
          .from('routes')
          .select('id, status')
          .eq('id', draftId)
          .maybeSingle();
      expect(
        syncedRow,
        isNotNull,
        reason: "Taslak gerçek Supabase'e senkronize olmalıydı",
      );
      expect(syncedRow!['status'], 'draft');

      // Harita ekranına dön, "Profilim"e git. `tester.pageBack()` iOS'ta
      // Cupertino geri butonu ARAR — bu uygulama platform ne olursa olsun
      // Material `AppBar` kullanıyor (`BackButton`), o yüzden doğrudan onu
      // hedefliyoruz.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Profilim'));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.text('Taslak'), findsWidgets);
      await tester.tap(find.text('Adsız rota').first);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Rota detayında "Yayınla" butonu görünmeli (sahip + hâlâ draft).
      expect(find.text('Yayınla'), findsOneWidget);
      await tester.tap(find.text('Yayınla'));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.text('Yayınla'), findsNothing);

      // Nihai gerçek: GERÇEK Supabase'te satır GERÇEKTEN published oldu.
      final publishedRow = await Supabase.instance.client
          .from('routes')
          .select('status')
          .eq('id', draftId)
          .single();
      expect(publishedRow['status'], 'published');

      // --- Sil (Sprint 4.3'ün asıl kabul kriteri) — kendi rotasını
      // GERÇEKTEN kalıcı olarak siler. ---
      await tester.tap(find.byTooltip('Rotayı sil'));
      await tester.pumpAndSettle();
      expect(find.text('Rotayı sil'), findsWidgets);
      await tester.tap(find.text('Sil').last);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      final deletedRow = await Supabase.instance.client
          .from('routes')
          .select('id')
          .eq('id', draftId)
          .maybeSingle();
      expect(
        deletedRow,
        isNull,
        reason: "Sil'e dokununca satır GERÇEKTEN silinmeliydi",
      );
    },
  );
}
