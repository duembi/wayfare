import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Keşif listesindeki tek bir rota satırı — başlık + mesafe/süre/tırmanış/
/// uzaklık metrikleri (Sprint 2.1 kabul kriteri "Rota metrikleri").
final class RouteSummaryCard extends StatelessWidget {
  /// [summary] için bir kart oluşturur.
  const RouteSummaryCard({required this.summary, super.key});

  /// Gösterilecek rota özeti.
  final RouteSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return WfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(summary.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: WfSpacing.sm),
          Wrap(
            spacing: WfSpacing.lg,
            runSpacing: WfSpacing.sm,
            children: [
              WfStatChip(
                label: l10n.routeEditorDistanceLabel,
                value: formatDistance(summary.lengthM),
              ),
              if (summary.estDurationS != null)
                WfStatChip(
                  label: l10n.routeEditorDurationLabel,
                  value: formatDuration(summary.estDurationS!.toDouble()),
                ),
              if (summary.elevationGainM != null)
                WfStatChip(
                  label: l10n.routeEditorElevationLabel,
                  value: '${summary.elevationGainM!.round()} m',
                ),
              WfStatChip(
                label: l10n.discoveryDistanceAwayLabel,
                value: formatDistance(summary.distanceM),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
