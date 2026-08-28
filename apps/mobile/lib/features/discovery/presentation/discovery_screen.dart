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
                const SizedBox(height: WfSpacing.sm),
                _RadiusFilterRow(
                  state: state,
                  onRadiusSelected: controller.setRadius,
                ),
              ],
            ),
          ),
          Expanded(
            child: _ResultsList(
              state: state,
              l10n: l10n,
              onLoadMore: controller.loadMore,
            ),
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

/// Sabit mesafe ön-ayarları (backlog: "discover_routes sabit 15km arama
/// yarıçapı" hiç açık değildi) — mod/kategori çip satırlarıyla aynı
/// desen: seçili çip'e tekrar dokunmak filtreyi SIFIRLAMAZ (mesafenin
/// "Hepsi" karşılığı yok, her zaman bir değer seçili olmalı).
const _radiusPresetsM = [5000.0, 15000.0, 30000.0, 50000.0];

final class _RadiusFilterRow extends StatelessWidget {
  const _RadiusFilterRow({required this.state, required this.onRadiusSelected});

  final DiscoveryState state;
  final ValueChanged<double> onRadiusSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Mod/kategori satırlarının aksine (`Wrap`) burada BİLEREK tek satır
    // yatay kaydırma kullanıyoruz: `Wrap` metin ölçeği büyüdüğünde
    // (Sprint 2.4, Prensip 6) birden fazla satıra taşıp altındaki sonuç
    // listesinin `Expanded` alanını sıkıştırıyordu (gerçek widget testiyle
    // yakalandı — bkz. "%200 metin ölçeği" testi). Görünür bir üst etiket
    // yerine `Semantics.label` kullanmak dikey yer kaplamadan ekran
    // okuyucuya bağlam veriyor.
    return Semantics(
      container: true,
      label: l10n.discoveryRadiusLabel,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final radiusM in _radiusPresetsM) ...[
              WfChip(
                label: _radiusLabel(l10n, radiusM),
                selected: state.radiusM == radiusM,
                onSelected: (_) => onRadiusSelected(radiusM),
              ),
              const SizedBox(width: WfSpacing.sm),
            ],
          ],
        ),
      ),
    );
  }

  String _radiusLabel(AppLocalizations l10n, double radiusM) =>
      switch (radiusM) {
        5000.0 => l10n.discoveryRadius5km,
        15000.0 => l10n.discoveryRadius15km,
        30000.0 => l10n.discoveryRadius30km,
        50000.0 => l10n.discoveryRadius50km,
        _ => throw ArgumentError('Bilinmeyen mesafe ön-ayarı: $radiusM'),
      };
}

final class _ResultsList extends StatelessWidget {
  const _ResultsList({
    required this.state,
    required this.l10n,
    required this.onLoadMore,
  });

  final DiscoveryState state;
  final AppLocalizations l10n;
  final VoidCallback onLoadMore;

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
    // Backlog: "discover_routes basit LIMIT/OFFSET sayfalama kullanıyor" —
    // liste SONUNDA, [DiscoveryState.hasMore] iken bir "daha fazla yükle"
    // düğmesi/yükleniyor göstergesi eklenir (bkz. `DiscoveryController.
    // loadMore`). Sonsuz kaydırma (scroll pozisyonunu dinlemek) YERİNE
    // bilinçli olarak açık bir düğme: bu ekranda liste zaten kısa filtre
    // satırlarının altında, otomatik tetiklenen bir ağ isteği (kullanıcı
    // sadece göz atarken) `route_editor`'ın debounce felsefesiyle aynı
    // "gereksiz istek atma" kaygısına aykırı olurdu.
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
