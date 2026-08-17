import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/discovery/application/discovery_providers.dart';
import 'package:routes/features/discovery/application/discovery_state.dart';
import 'package:routes/features/discovery/presentation/route_summary_card.dart';
import 'package:routes/features/discovery/presentation/routes_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Keşif ekranı — "mod → kategori → sonuç" filtre akışı (Sprint 2.1).
/// Tek ekran: üstte mod + kategori çip'leri, altta canlı güncellenen rota
/// listesi. Ayrı bir sihirbaz/adım ekranı DEĞİL — filtreler her zaman
/// görünür, seçim değişince liste otomatik yeniden sorgular (bkz.
/// `DiscoveryController._search`).
final class DiscoveryScreen extends ConsumerWidget {
  /// [DiscoveryScreen] oluşturur.
  const DiscoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(discoveryControllerProvider);
    final controller = ref.read(discoveryControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.discoveryTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(WfSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ModeFilterRow(
                  state: state,
                  onModeSelected: controller.setMode,
                ),
                const SizedBox(height: WfSpacing.sm),
                _CategoryFilterRow(
                  state: state,
                  onCategoryToggled: controller.toggleCategory,
                ),
              ],
            ),
          ),
          Expanded(
            child: _ResultsList(state: state, l10n: l10n),
          ),
        ],
      ),
    );
  }
}

final class _ModeFilterRow extends StatelessWidget {
  const _ModeFilterRow({required this.state, required this.onModeSelected});

  final DiscoveryState state;
  final ValueChanged<TravelMode?> onModeSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Wrap(
      spacing: WfSpacing.sm,
      children: [
        WfChip(
          label: l10n.discoveryModeAll,
          selected: state.mode == null,
          onSelected: (_) => onModeSelected(null),
        ),
        for (final mode in TravelMode.values)
          WfChip(
            label: _modeLabel(l10n, mode),
            selected: state.mode == mode,
            onSelected: (_) => onModeSelected(mode),
          ),
      ],
    );
  }

  String _modeLabel(AppLocalizations l10n, TravelMode mode) => switch (mode) {
    TravelMode.walk => l10n.routeEditorModeWalk,
    TravelMode.bike => l10n.routeEditorModeBike,
    TravelMode.scooter => l10n.routeEditorModeScooter,
  };
}

final class _CategoryFilterRow extends StatelessWidget {
  const _CategoryFilterRow({
    required this.state,
    required this.onCategoryToggled,
  });

  final DiscoveryState state;
  final ValueChanged<RouteCategory> onCategoryToggled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Wrap(
      spacing: WfSpacing.sm,
      runSpacing: WfSpacing.sm,
      children: [
        for (final category in RouteCategory.values)
          WfChip(
            label: _categoryLabel(l10n, category),
            selected: state.categories.contains(category),
            onSelected: (_) => onCategoryToggled(category),
          ),
      ],
    );
  }

  String _categoryLabel(AppLocalizations l10n, RouteCategory category) =>
      switch (category) {
        RouteCategory.nature => l10n.discoveryCategoryNature,
        RouteCategory.culture => l10n.discoveryCategoryCulture,
        RouteCategory.fashion => l10n.discoveryCategoryFashion,
        RouteCategory.art => l10n.discoveryCategoryArt,
        RouteCategory.food => l10n.discoveryCategoryFood,
        RouteCategory.history => l10n.discoveryCategoryHistory,
        RouteCategory.nightlife => l10n.discoveryCategoryNightlife,
      };
}

final class _ResultsList extends StatelessWidget {
  const _ResultsList({required this.state, required this.l10n});

  final DiscoveryState state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    // Yükleniyor göstergesi ESKİ sonuçların üstüne bindirilir (silinmez) —
    // bkz. DiscoveryState.results doc'u.
    if (state.results.isEmpty && state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.failure != null && state.results.isEmpty) {
      return Center(child: Text(routesFailureMessage(l10n, state.failure!)));
    }
    if (state.results.isEmpty) {
      return Center(child: Text(l10n.discoveryEmptyHint));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(WfSpacing.md),
      itemCount: state.results.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: WfSpacing.sm),
      itemBuilder: (context, index) {
        final summary = state.results[index];
        return InkWell(
          onTap: () => context.push('/route/${summary.id}'),
          child: RouteSummaryCard(summary: summary),
        );
      },
    );
  }
}
