import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/auth/application/auth_providers.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Korumalı ana ekran — `/` rotası. Oturum çözülürken (secure storage'dan
/// okuma) splash görevi gören bir yükleniyor göstergesi gösterir; go_router
/// zaten oturum yoksa buraya hiç izin vermez (bkz. `app/router.dart`).
final class HomeScreen extends ConsumerStatefulWidget {
  /// [HomeScreen] oluşturur.
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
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
    final authState = ref.watch(authStateProvider);

    if (authState.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(l10n.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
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
