import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

Future<void> main() async {
  // Sır koda hardcode edilmez (CLAUDE.md kural 6): DSN --dart-define ile
  // verilir, ör. `flutter run --dart-define=SENTRY_DSN=...`. Boş bırakılırsa
  // Sentry SDK'sı sessizce no-op olur — DSN'siz lokal geliştirme güvenli.
  const sentryDsn = String.fromEnvironment('SENTRY_DSN');

  await SentryFlutter.init(
    (options) => options.dsn = sentryDsn,
    appRunner: () => runApp(const MyApp()),
  );
}

/// Uygulamanın kök widget'ı.
class MyApp extends StatelessWidget {
  /// [MyApp] oluşturur.
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
      home: const MyHomePage(),
    );
  }
}

/// Uygulamanın ana ekranı.
class MyHomePage extends StatefulWidget {
  /// [MyHomePage] oluşturur.
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;

  void _incrementCounter() {
    setState(() {
      _counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    // AppLocalizations.of asla null dönmez: bu context, MaterialApp'in
    // kurduğu Localizations'ın altında.
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(l10n.appName),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            Text(l10n.counterButtonPushedLabel),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _incrementCounter,
        tooltip: l10n.incrementTooltip,
        child: const Icon(Icons.add),
      ),
    );
  }
}
