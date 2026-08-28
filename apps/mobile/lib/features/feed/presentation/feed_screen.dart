import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/discovery/presentation/route_summary_card.dart';
import 'package:routes/features/discovery/presentation/routes_failure_l10n.dart';
import 'package:routes/features/feed/application/feed_providers.dart';
import 'package:routes/features/feed/application/feed_state.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Takip akışı ekranı (Faz 4, Sprint 4.2) — SADECE takip edilen
/// kullanıcıların yayınladığı rotaları, en yeniden en eskiye gösterir.
/// `DiscoveryScreen`'in AKSİNE filtre satırı YOK — akışın kendine özgü bir
/// filtresi olmadığından (bkz. `FeedState`'in dosya başı doc'u).
final class FeedScreen extends ConsumerWidget {
  /// [FeedScreen] oluşturur.
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(feedControllerProvider);
    final controller = ref.read(feedControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.feedTitle)),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: _FeedList(
          state: state,
          l10n: l10n,
          onLoadMore: controller.loadMore,
        ),
      ),
    );
  }
}

final class _FeedList extends StatelessWidget {
  const _FeedList({
    required this.state,
    required this.l10n,
    required this.onLoadMore,
  });

  final FeedState state;
  final AppLocalizations l10n;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    // `_ResultsList`'in (discovery_screen.dart) AYNI gerekçeli deseni —
    // yükleniyor göstergesi ESKİ sonuçların üstüne bindirilir, silinmez.
    if (state.results.isEmpty && state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.failure != null && state.results.isEmpty) {
      // `RefreshIndicator` boş bir liste üzerinde de çalışabilsin diye
      // (aksi halde kaydırma-yenileme jesti hiç algılanmaz) hata metni
      // kaydırılabilir bir listeye sarılıyor.
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(WfSpacing.lg),
            child: Center(
              child: Text(routesFailureMessage(l10n, state.failure!)),
            ),
          ),
        ],
      );
    }
    if (state.results.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(WfSpacing.lg),
            child: Center(child: Text(l10n.feedEmptyHint)),
          ),
        ],
      );
    }

    final itemCount = state.results.length + (state.hasMore ? 1 : 0);
    return ListView.separated(
      padding: const EdgeInsets.all(WfSpacing.md),
      itemCount: itemCount,
      separatorBuilder: (context, index) =>
          const SizedBox(height: WfSpacing.sm),
      itemBuilder: (context, index) {
        if (index >= state.results.length) {
          return Center(
            child: state.isLoadingMore
                ? const Padding(
                    padding: EdgeInsets.all(WfSpacing.md),
                    child: CircularProgressIndicator(),
                  )
                : TextButton(
                    onPressed: onLoadMore,
                    child: Text(l10n.discoveryLoadMore),
                  ),
          );
        }
        final summary = state.results[index];
        return InkWell(
          onTap: () => context.push('/route/${summary.id}'),
          child: RouteSummaryCard(summary: summary),
        );
      },
    );
  }
}
