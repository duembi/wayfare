import 'package:adapters/adapters.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/router.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    // Varsayılan SharedPreferences şifrelenmemiştir — oturum token'ları
    // flutter_secure_storage'da (Keychain/Keystore) tutulur (Sprint 1.1
    // kabul kriteri).
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureLocalStorage(),
    ),
  );

  // Sır koda hardcode edilmez: DSN --dart-define ile verilir, ör.
  // `flutter run --dart-define=SENTRY_DSN=...`. Boş bırakılırsa Sentry
  // SDK'sı sessizce no-op olur — DSN'siz lokal geliştirme güvenli.
  const sentryDsn = String.fromEnvironment('SENTRY_DSN');

  await SentryFlutter.init(
    (options) => options.dsn = sentryDsn,
    appRunner: () => runApp(const ProviderScope(child: MyApp())),
  );
}

/// Uygulamanın kök widget'ı.
final class MyApp extends ConsumerWidget {
  /// [MyApp] oluşturur.
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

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
      routerConfig: router,
    );
  }
}
