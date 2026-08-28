import 'package:adapters/adapters.dart';
import 'package:design_system/design_system.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/router.dart';
import 'package:routes/app/shared_preferences_provider.dart';
import 'package:routes/features/notifications/application/notification_providers.dart';
import 'package:routes/features/sync/application/sync_providers.dart';
import 'package:routes/features/sync/presentation/connectivity_banner.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Harita kamerasının konumu uygulama açılışları arasında hatırlanıyor
  // (Sprint 1.2 kabul kriteri) — hassas olmadığı için shared_preferences
  // yeterli, secure storage'a gerek yok. Supabase.initialize buna bağımlı
  // değil (kendi storage'ı SecureLocalStorage) — perf-profiler statik
  // incelemesinde bulundu: ikisini art arda beklemek yerine paralel başlat.
  final sharedPreferencesFuture = SharedPreferences.getInstance();

  // Sırlar koda hardcode edilmez (CLAUDE.md kural 6): --dart-define ile
  // verilir. Lokal Supabase CLI'nin URL/publishable key'i sabit ve sır
  // değildir (bkz. infra/supabase) — dart-define verilmezse ona düşer,
  // böylece `flutter run` ekstra bayrak gerekmeden lokal Supabase'e bağlanır.
  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'http://127.0.0.1:54321',
  );
  // `anonKey` (legacy JWT) yerine `publishableKey` — supabase_flutter
  // 2.17.2'de anonKey deprecated, gelecek major sürümde kaldırılacak.
  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH',
  );

  final supabaseFuture = Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    // Varsayılan SharedPreferences şifrelenmemiştir — oturum token'ları
    // flutter_secure_storage'da (Keychain/Keystore) tutulur (Sprint 1.1
    // kabul kriteri).
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureLocalStorage(),
    ),
  );

  // ADR-0009 — push bildirimlerinin ön koşulu. `google-services.json`
  // henüz bu depoda YOK (bkz. ADR-0009'un "Fazlama" kararı, bir Firebase
  // konsolu projesi gerektiriyor) — bu durumda `initializeApp` fırlar.
  // MapTiler API anahtarının eksik olduğu senaryoyla AYNI "best-effort,
  // eksik yapılandırma UYGULAMAYI ÇÖKERTMEZ" felsefesi: push kaydı
  // sessizce çalışmaz, uygulamanın geri kalanı normal işlemeye devam eder.
  final firebaseFuture = Firebase.initializeApp().then(
    (_) {},
    onError: (_) {},
  );

  final sharedPreferences = await sharedPreferencesFuture;
  await supabaseFuture;
  await firebaseFuture;

  // Sır koda hardcode edilmez: DSN --dart-define ile verilir, ör.
  // `flutter run --dart-define=SENTRY_DSN=...`. Boş bırakılırsa Sentry
  // SDK'sı sessizce no-op olur — DSN'siz lokal geliştirme güvenli.
  const sentryDsn = String.fromEnvironment('SENTRY_DSN');

  await SentryFlutter.init(
    (options) => options.dsn = sentryDsn,
    appRunner: () => runApp(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

/// Uygulamanın kök widget'ı.
final class MyApp extends ConsumerWidget {
  /// [MyApp] oluşturur.
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Sprint 1.4: bağlantı geldiğinde bekleyen outbox girdilerini
    // otomatik senkronize eder. Değeri (void) hiç değişmediği için bu
    // watch gereksiz rebuild'e yol açmaz — sadece dinleyiciyi uygulamanın
    // ömrü boyunca canlı tutar (bkz. sync_providers.dart doc'u).
    //
    // Faz 4, Sprint 4.5 — giriş/çıkışta push token kaydı ve bir push
    // bildirimine dokunulunca doğru ekrana yönlendirme (bkz.
    // notification_providers.dart doc'ları) AYNI desenle eklendi.
    ref
      ..watch(outboxAutoSyncProvider)
      ..watch(pushRegistrationProvider)
      ..watch(notificationTapNavigationProvider);

    return MaterialApp.router(
      // `onGenerateTitle`'a verilen context, MaterialApp'in kendi kurduğu
      // Localizations'ın ALTINDA — bu yüzden burada (build(context)'in
      // kendisinde değil) AppLocalizations.of çağrılabiliyor.
      onGenerateTitle: (context) =>
          // AppLocalizations.of asla null dönmez: localizationsDelegates ve
          // supportedLocales aşağıda her zaman kurulu.
          AppLocalizations.of(context)!.appName,
      theme: WfTheme.light(),
      darkTheme: WfTheme.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeResolutionCallback: (locale, supportedLocales) {
        final matches =
            locale != null &&
            supportedLocales.any((l) => l.languageCode == locale.languageCode);
        if (matches) return locale;
        // Varsayılan dil tr; desteklemediğimiz bir cihaz diline karşı ise
        // sessizce tr'ye değil, en'e düşüyoruz.
        return const Locale('en');
      },
      // Bağlantı göstergesini her ekranın ÜSTÜNE, tek bir yerden ekler —
      // her ekranın kendi build()'ine ayrı ayrı eklemek yerine (Sprint
      // 1.4: "UI'da açık, gizli değil").
      builder: (context, child) => Column(
        children: [
          const SafeArea(bottom: false, child: ConnectivityBanner()),
          Expanded(child: child ?? const SizedBox.shrink()),
        ],
      ),
      routerConfig: router,
    );
  }
}
