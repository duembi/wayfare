import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/features/route_editor/application/route_editor_controller.dart';
import 'package:routes/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A'dan Z'ye entegrasyon testleri — GERÇEK bir simulator/cihazda, GERÇEK
/// yerel Supabase'e (`supabase start`) ve GERÇEK yerel Valhalla'ya karşı
/// (bkz. `infra/`). Mock/fake YOK — `main.dart`'ın kendi `Supabase.initialize`
/// çağrısıyla AYNI URL/publishable key'e bağlanır (varsayılan değerler
/// yerel Supabase'in sabit dev anahtarları, bkz. main.dart'ın doc'u).
///
/// Projenin mevcut test felsefesiyle AYNI ("gerçek altyapıya karşı test et,
/// mock'lama") — sadece widget seviyesinden cihaz seviyesine taşınmış hali.

const supabaseUrl = 'http://127.0.0.1:54321';
const supabasePublishableKey = 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH';

// `packages/adapters/test/src/supabase_social_adapter_test.dart`'ın AYNI
// deseni: bir kullanıcıyı moderatöre yükseltmenin GERÇEK yolu SADECE
// `service_role` (RLS'i bypass eden) — `authenticated`'ın kendi
// `role` sütununu değiştirme yetkisi KASITLI olarak yok
// (`0014_moderation.sql`). Yerel dev sabit demo anahtarı, sır DEĞİL.
const _serviceRoleKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIs'
    'ImV4cCI6MTk4MzgxMjk5Nn0.'
    'EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU';

/// RLS'i bypass eden bir istemci — bir kullanıcının GÖREMEYECEĞİ satırları
/// (ör. başka birinin bildirimleri) test doğrulaması için okumak üzere.
/// ÇAĞIRAN taraf `dispose()` etmeli.
SupabaseClient serviceRoleClient() => SupabaseClient(
  supabaseUrl,
  _serviceRoleKey,
);

/// [userId]'yi GERÇEK Supabase'te moderatöre yükseltir — moderasyon/AI
/// taslakları yolculuklarının ortak ön koşulu.
Future<void> promoteToModerator(String userId) async {
  final adminClient = SupabaseClient(supabaseUrl, _serviceRoleKey);
  await adminClient
      .from('profiles')
      .update({'role': 'moderator'})
      .eq('id', userId);
  await adminClient.dispose();
}

/// Her test dosyası kendi izole kullanıcılarını üretir — paralel/ardışık
/// testlerin birbirinin auth durumunu kirletmemesi için (aynı e-posta ile
/// iki kez sign-up denemek `authFailureMessage`'a düşer).
String uniqueEmail(String tag) =>
    'e2e-$tag-${DateTime.now().microsecondsSinceEpoch}@example.com';

const testPassword = 'StrongPass123!';

/// Simulator'ün TCC (izin) durumu her `flutter test` yeniden yüklemesinde
/// GÜVENİLİR kalmıyor (canlı doğrulandı: `xcrun simctl privacy grant
/// location` bir önceki testte işe yaramışken bir sonrakinde sessizce
/// sıfırlanmış bulundu) — bu SADECE bir OS izin diyaloğu meselesi, iş
/// mantığının bir parçası DEĞİL. Bu yüzden auth/DB/Valhalla/sync GERÇEK
/// kalırken (bkz. dosyanın doc'u), TEK bir istisna: konum izninin kendisi
/// hep "verilmiş" sayılır — GERÇEK bir konum döner (Ankara/Çankaya,
/// Faz 5'in pilot bbox'ı), sadece OS'un kendi izin diyaloğu atlanır.
final class _AlwaysGrantedLocationPort implements LocationPort {
  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      const LocationPermissionGranted();

  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      const LocationPermissionGranted();

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<LatLng> getCurrentPosition() async =>
      const LatLng(latitude: 39.925, longitude: 32.837);

  @override
  Stream<LatLng> positionStream() => const Stream.empty();
}

Future<void> ensureSupabaseInitialized() async {
  // Testler ardışık çalışırken main.dart hiç çağrılmıyor — Supabase.instance
  // ilk testte initialize edilir, sonrakiler zaten-initialize durumunu
  // sessizce kabul eder (supabase_flutter bunu tekrar çağırmaya izin
  // vermiyor, o yüzden try/catch ile idempotent hale getiriyoruz).
  try {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  } on Object catch (_) {
    // Zaten initialize edilmiş — bu testin AMACI için sorun değil, her
    // testin kendi signOut+signUp'ı zaten temiz bir oturuma başlıyor.
  }
}

/// Uygulamayı GERÇEK provider'larla (fake YOK) pump eder — main.dart'ın
/// `runApp`'ının test edilebilir hâli. `sharedPreferencesProvider` async
/// kurulum gerektirdiği için override edilir (main.dart'taki AYNI gerekçe),
/// geri kalan HER ŞEY (auth, konum, keşif, sync...) gerçek adapter'ları
/// kullanır.
///
/// `UncontrolledProviderScope` ile kurulan container'ı DÖNER — bazı
/// testlerin (ör. rota editörü) haritaya piksel-hassas dokunmak yerine
/// `RouteEditorController.addWaypoint`'i DOĞRUDAN çağırması gerekiyor;
/// MapLibre native bir platform view olduğu için ekran koordinatından
/// gerçek dünya koordinatına dönüşümü otomatik testte GÜVENİLİR biçimde
/// simüle etmenin bir yolu yok (bu, iş mantığını/senkronu/backend'i
/// atlamak DEĞİL — sadece maplibre_gl'in kendi gesture->coordinate
/// dönüşümünü, ki bu ayrı bir concern).
Future<ProviderContainer> pumpRealApp(WidgetTester tester) async {
  await ensureSupabaseInitialized();
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  await Supabase.instance.client.auth.signOut();

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      locationPortProvider.overrideWithValue(_AlwaysGrantedLocationPort()),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const MyApp()),
  );
  await tester.pumpAndSettle(const Duration(seconds: 2));
  return container;
}

/// Sign-in ekranından başlayıp yeni bir hesap açar ve konum iznini
/// onaylayarak ana harita ekranına kadar götürür — HEMEN HEMEN her
/// yolculuğun ortak ön koşulu, tekrar tekrar elle yazmamak için.
Future<void> signUpAndReachHome(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  // /sign-in ekranı — "hesabın yok mu" linkine dokun.
  final noAccountLink = find.byWidgetPredicate(
    (w) => w is TextButton || w is OutlinedButton || w is ElevatedButton,
  );
  expect(noAccountLink, findsWidgets);

  // WfButton.text bir alt widget'a sarıyor — metne göre dokunmak daha
  // güvenilir (WfButton'un iç implementasyonuna bağımlı kalmadan).
  await tester.tap(find.text('Hesabın yok mu? Kayıt ol'));
  await tester.pumpAndSettle();

  final fields = find.byType(TextField);
  expect(fields, findsNWidgets(2));
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);
  await tester.tap(find.text('Kayıt ol'));
  // Gerçek bir ağ çağrısı (yerel GoTrue) — pumpAndSettle animasyon
  // döngüsüne takılmasın diye sabit bir bekleme + settle.
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle(const Duration(seconds: 3));

  // Konum izni ekranı — "İzin ver" (OS izni zaten `xcrun simctl privacy`
  // ile önceden verildi, bu tıklama sadece uygulama durumunu senkronlar).
  if (find.text('İzin ver').evaluate().isNotEmpty) {
    await tester.tap(find.text('İzin ver'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
  }
}

/// `signUpAndReachHome`'un AKSİNE — YENİ hesap AÇMAZ, VAR OLAN bir hesapla
/// giriş yapar. Aynı kullanıcıya GERİ dönmek gereken yolculuklarda kullanılır
/// (ör. bir bildirim kutusunu kontrol etmek için).
Future<void> signInAndReachHome(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  final fields = find.byType(TextField);
  expect(fields, findsNWidgets(2));
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);
  // [gerçek cihazda bulunan bug, düzeltildi] "Giriş yap" hem AppBar
  // başlığında hem buton etiketinde AYNI metin — `find.text(...).last`
  // hangisinin ÖNCE geldiğine güvenip YANLIŞ widget'a (statik başlık
  // metnine) dokunabiliyordu, sessizce hiçbir şey yapmadan (submit
  // TETİKLENMİYORDU). `ElevatedButton` tipiyle SADECE gerçek butonu
  // hedefliyoruz (`WfButton.primary`'nin altında yattığı tip).
  await tester.tap(find.widgetWithText(ElevatedButton, 'Giriş yap'));
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle(const Duration(seconds: 3));

  if (find.text('İzin ver').evaluate().isNotEmpty) {
    await tester.tap(find.text('İzin ver'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
  }
}

/// Faz 5'in pilot bbox'ından (Ankara/Çankaya) GERÇEK bir AI taslak rota
/// üretir — `poi-ingest` + `ai-route-draft` Edge Function'larını GERÇEK
/// yerel Valhalla'ya karşı doğrudan çağırarak (aynı Supabase istemcisi
/// üzerinden — `functions.invoke`, ayrı bir HTTP istemcisi gerekmez).
/// AI taslakları moderasyon ekranının HİÇBİR mobil UI yolu olmadığı için
/// (bilerek — bkz. `poi-ingest/index.ts`'in doc'u, geliştirici elle
/// tetikler) bu SADECE bir test kurulum yardımcısı, gerçek bir kullanıcı
/// eylemi DEĞİL.
Future<void> seedAiDraftRoute() async {
  await Supabase.instance.client.functions.invoke(
    'poi-ingest',
    body: {
      'bbox': {
        'south': 39.905,
        'west': 32.805,
        'north': 39.940,
        'east': 32.840,
      },
    },
  );
  await Supabase.instance.client.functions.invoke(
    'ai-route-draft',
    body: {
      'bbox': {
        'south': 39.905,
        'west': 32.805,
        'north': 39.940,
        'east': 32.840,
      },
    },
  );
}

/// Harita ekranındayken (`signUpAndReachHome` sonrası) rota çizip GERÇEK
/// Supabase'e senkronize eder ve HEMEN yayınlar — `RouteSummary`/
/// `RouteDetail` gerektiren yolculukların (keşif, sosyal) ortak ön koşulu.
/// Döndürülen id, senkronize olmuş satırın GERÇEK `routes.id`'si.
Future<String> createAndPublishRoute(
  WidgetTester tester,
  ProviderContainer container, {
  LatLng a = const LatLng(latitude: 39.925, longitude: 32.837),
  LatLng b = const LatLng(latitude: 39.928, longitude: 32.840),
}) async {
  await tester.tap(find.byTooltip('Rota çiz'));
  await tester.pumpAndSettle();

  final editor = container.read(routeEditorControllerProvider.notifier);
  await editor.initialLoad;
  editor
    ..addWaypoint(a)
    ..addWaypoint(b);

  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle(const Duration(seconds: 3));

  final draftId = editor.draftId;

  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Profilim'));
  await tester.pumpAndSettle(const Duration(seconds: 2));
  // Bu profil taramasında BİRDEN FAZLA "Adsız rota" birikmiş olabilir
  // (her testin kendi taze kullanıcısı olsa da, aynı test dosyası birden
  // fazla rota oluşturuyorsa) — EN SON eklenen en üstte listelendiği için
  // `.first` güvenilir.
  await tester.tap(find.text('Adsız rota').first);
  await tester.pumpAndSettle(const Duration(seconds: 2));

  await tester.tap(find.text('Yayınla'));
  await tester.pumpAndSettle(const Duration(seconds: 2));

  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();

  return draftId;
}
