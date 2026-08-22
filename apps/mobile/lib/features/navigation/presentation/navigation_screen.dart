import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/navigation/application/navigation_providers.dart';
import 'package:routes/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

/// Aktif navigasyon oturumunu gösteren minimal ekran (Faz 3 "Sesli
/// yönlendirme (TTS, çok dilli)" görevinin UI ayağı).
///
/// Bu widget `NavigationController`'ı sadece İZLER — geçiş mantığının
/// TAMAMI `packages/core`'daki `reduce`'a ait (bkz.
/// `navigation_providers.dart` dosya başı doc'u), burada hiçbir navigasyon
/// KARARI verilmiyor, sadece mevcut `NavState`'e göre uygun görünüm
/// seçiliyor.
///
/// Bu ekrana girmeden ÖNCE bir yerde
/// `ref.read(navigationControllerProvider.notifier).start(plan)`
/// çağrılmış olması beklenir (ör. rota detay/editör ekranındaki bir
/// "navigasyonu başlat" düğmesi — bu görevin kapsamı dışında, bkz. görev
/// raporu). Ekranın kendisi bilerek hiçbir `initState` yan etkisi
/// TAŞIMAZ — `start` hiç çağrılmadan buraya girilirse `NavIdle` mesajı
/// gösterilir.
final class NavigationScreen extends ConsumerWidget {
  /// [NavigationScreen] oluşturur.
  const NavigationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(navigationControllerProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navigationTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(WfSpacing.md),
          child: switch (state) {
            NavIdle() => Center(child: Text(l10n.navigationIdleMessage)),
            NavPlanning() => const Center(child: CircularProgressIndicator()),
            final NavActive a => _ActiveView(state: a, l10n: l10n),
            NavRerouting() => _ReroutingView(l10n: l10n),
            NavOffRoute() => _OffRouteView(l10n: l10n),
            final NavArrived arr => _ArrivedView(
              summary: arr.summary,
              l10n: l10n,
              ref: ref,
            ),
          },
        ),
      ),
      floatingActionButton: state is NavIdle || state is NavArrived
          ? null
          : FloatingActionButton.extended(
              onPressed: () =>
                  ref.read(navigationControllerProvider.notifier).cancel(),
              icon: const Icon(Icons.close),
              label: Text(l10n.navigationCancelButton),
            ),
    );
  }
}

/// `NavActive`: sıradaki manevranın talimatı + kalan mesafe.
final class _ActiveView extends StatelessWidget {
  const _ActiveView({required this.state, required this.l10n});

  final NavActive state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final maneuvers = flattenManeuvers(state.plan);
    final instruction = state.currentManeuverIndex < maneuvers.length
        ? maneuvers[state.currentManeuverIndex].instruction
        : l10n.navigationContinueMessage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WfCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                instruction,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: WfSpacing.sm),
              Text(
                formatDistance(state.distanceToNextManeuverM),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// `NavRerouting`: sapma sonrası yeni rota hesaplanırken gösterilen
/// gösterge.
final class _ReroutingView extends StatelessWidget {
  const _ReroutingView({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: WfSpacing.md),
          Text(l10n.navigationReroutingMessage),
        ],
      ),
    );
  }
}

/// `NavOffRoute`: kullanıcı planlanan rotadan saptığında gösterilen banner
/// — `ConnectivityBanner`'ın (Sprint 1.4) `errorContainer` kullanan aynı
/// görsel dili.
final class _OffRouteView extends StatelessWidget {
  const _OffRouteView({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return WfCard(
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: colorScheme.error),
          const SizedBox(width: WfSpacing.sm),
          Expanded(
            child: Text(
              l10n.navigationOffRouteMessage,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}

/// `NavArrived`: tamamlanma özeti (mesafe/süre/tırmanış) + kaydedilen izin
/// rota kapsama oranı (`onRouteFraction`, Faz 3 "map matching") + izi GPX
/// olarak paylaşma düğmesi (Faz 3 "iz kaydı").
///
/// `track`/`plan`, `NavState.NavArrived`'ın KENDİSİNDE bulunmuyor (bkz.
/// `NavigationController._lastPlan` doc'u) — bu yüzden `ref.read` ile
/// controller'dan (watch DEĞİL — bu ekran zaten üstteki `NavigationScreen`
/// `build`'inde TÜM `NavState`'i `watch` ediyor; `NavArrived`'a
/// girildiğinde iz/plan artık DEĞİŞMEZ, tekrar tekrar watch etmenin
/// gerekçesi yok, bkz. CLAUDE.md kural 4'ün ruhu — bu widget harita
/// değil ama aynı "gereksiz yeniden-izlemeden kaçın" mantığı) düz
/// getter'lar üzerinden okunuyor.
final class _ArrivedView extends StatelessWidget {
  const _ArrivedView({
    required this.summary,
    required this.l10n,
    required this.ref,
  });

  final NavCompletionSummary summary;
  final AppLocalizations l10n;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final elevationGainM = summary.elevationGainM;
    final controller = ref.read(navigationControllerProvider.notifier);
    final track = controller.recordedTrack;
    final plan = controller.currentPlan;
    final coverage = plan != null ? onRouteFraction(plan, track) : null;

    return Center(
      child: WfCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.navigationArrivedTitle,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: WfSpacing.md),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                WfStatChip(
                  label: l10n.navigationDistanceLabel,
                  value: formatDistance(summary.distanceM),
                ),
                const SizedBox(width: WfSpacing.lg),
                WfStatChip(
                  label: l10n.navigationDurationLabel,
                  value: formatDuration(summary.durationS),
                ),
                if (elevationGainM != null) ...[
                  const SizedBox(width: WfSpacing.lg),
                  WfStatChip(
                    label: l10n.navigationElevationLabel,
                    value: '${elevationGainM.round()} m',
                  ),
                ],
              ],
            ),
            if (coverage != null) ...[
              const SizedBox(height: WfSpacing.md),
              Text(
                l10n.navigationRouteCoverageLabel(
                  (coverage * 100).round(),
                ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: WfSpacing.md),
            OutlinedButton.icon(
              onPressed: () => unawaited(_exportTrack(context, track)),
              icon: const Icon(Icons.share_outlined),
              label: Text(l10n.navigationExportTrackButton),
            ),
          ],
        ),
      ),
    );
  }

  /// Kaydedilen [track]'i bir `.gpx` dosyası olarak OS'un paylaşım
  /// sayfasına devreder — `route_editor_screen.dart`'ın `_exportGpx`'iyle
  /// AYNI desen (bellekten `XFile.fromData`, hiç diske yazmadan), tek
  /// fark `writeGpx` yerine zaman damgalı `writeGpxTrack` kullanılması.
  Future<void> _exportTrack(
    BuildContext context,
    List<TrackPoint> track,
  ) async {
    if (track.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.navigationExportTrackEmptyMessage)),
      );
      return;
    }

    final xmlContent = writeGpxTrack(
      name: l10n.navigationTrackDefaultName,
      points: track,
    );

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              utf8.encode(xmlContent),
              mimeType: 'application/gpx+xml',
            ),
          ],
          fileNameOverrides: const ['track.gpx'],
        ),
      );
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.navigationExportTrackError)),
      );
    }
  }
}
