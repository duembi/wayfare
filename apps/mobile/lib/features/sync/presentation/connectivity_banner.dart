import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/sync/application/sync_providers.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Bağlantı durumu göstergesi (Sprint 1.4 kabul kriteri: "UI'da açık,
/// gizli değil" — bir ayarlar menüsüne veya ikona gömülmez, çevrimdışıyken
/// doğrudan görünür bir şerit olarak gösterilir). `MyApp`'e uygulama
/// genelinde, her ekranın ÜSTÜNE yerleştirilir.
///
/// İlk bağlantı durumu bilinmeden (`AsyncValue.loading`) hiçbir şey
/// göstermez — "bağlantı yok" varsayımıyla yanlış pozitif bir uyarı
/// yanıp sönmesin.
final class ConnectivityBanner extends ConsumerWidget {
  /// [ConnectivityBanner] oluşturur.
  const ConnectivityBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final connectivity = ref.watch(isConnectedProvider);
    // Bu Riverpod sürümünde AsyncValue'nun `.valueOrNull`'ı yok, sadece
    // `.value` (zaten nullable) — Sprint 1.2'de router.dart'ta bulunan
    // aynı API farkı.
    final isOffline = connectivity.value == false;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: !isOffline
          ? const SizedBox.shrink(key: ValueKey('online'))
          : ColoredBox(
              key: const ValueKey('offline'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: WfSpacing.xs,
                    horizontal: WfSpacing.sm,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_off,
                        size: 16,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: WfSpacing.xs),
                      Flexible(
                        child: Text(
                          l10n.connectivityOfflineMessage,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
