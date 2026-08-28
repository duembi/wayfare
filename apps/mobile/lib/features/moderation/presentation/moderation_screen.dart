import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/moderation/application/moderation_providers.dart';
import 'package:routes/features/moderation/application/moderation_state.dart';
import 'package:routes/features/route_detail/presentation/social_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';

/// Moderasyon kuyruğu ekranı (Faz 4, Sprint 4.4) — bilinçli olarak BASİT:
/// hedefin (rota/yorum/kullanıcı) başlığı/içeriği gibi bir JOIN'e dayanan
/// zengin bağlam GÖSTERMİYOR, sadece rapor kaydının kendisi (bkz.
/// `ModeratorReport`'un dosya başı doc'u). Yetki kontrolü TAMAMEN sunucu
/// tarafında (RLS) — bu ekrana giriş noktası (`ProfileScreen`) zaten
/// SADECE `Profile.isModerator` iken gösteriliyor, ama biri buraya
/// doğrudan bir deep link'le gelse bile RLS boş/kısıtlı bir sonuç
/// döndürür, veri sızmaz.
final class ModerationScreen extends ConsumerWidget {
  /// [ModerationScreen] oluşturur.
  const ModerationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(moderationControllerProvider);
    final controller = ref.read(moderationControllerProvider.notifier);

    ref.listen(moderationControllerProvider, (previous, next) {
      final failure = next.failure;
      if (failure != null && failure != previous?.failure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(socialFailureMessage(l10n, failure))),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(l10n.moderationTitle)),
      body: _ModerationBody(state: state, l10n: l10n, controller: controller),
    );
  }
}

final class _ModerationBody extends StatelessWidget {
  const _ModerationBody({
    required this.state,
    required this.l10n,
    required this.controller,
  });

  final ModerationState state;
  final AppLocalizations l10n;
  final ModerationController controller;

  @override
  Widget build(BuildContext context) {
    if (state.isLoading && state.reports.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.failure != null && state.reports.isEmpty) {
      return Center(child: Text(socialFailureMessage(l10n, state.failure!)));
    }
    if (state.reports.isEmpty) {
      return Center(child: Text(l10n.moderationEmptyHint));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(WfSpacing.md),
      itemCount: state.reports.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: WfSpacing.sm),
      itemBuilder: (context, index) {
        final report = state.reports[index];
        return WfCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  WfChip(label: _targetTypeLabel(l10n, report.targetType)),
                  const SizedBox(width: WfSpacing.sm),
                  WfChip(label: _statusLabel(l10n, report.status)),
                  if (report.isOverdue) ...[
                    const SizedBox(width: WfSpacing.sm),
                    WfChip(label: l10n.moderationOverdueBadge),
                  ],
                ],
              ),
              const SizedBox(height: WfSpacing.sm),
              Text(report.reason),
              const SizedBox(height: WfSpacing.sm),
              Text(
                report.reporterUsername != null
                    ? '@${report.reporterUsername}'
                    : l10n.moderationSystemReporter,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: WfSpacing.sm),
              Row(
                children: [
                  if (report.status != ReportStatus.reviewed)
                    WfButton.text(
                      label: l10n.moderationMarkReviewedButton,
                      onPressed: () => controller.updateStatus(
                        report.id,
                        ReportStatus.reviewed,
                      ),
                    ),
                  if (report.status != ReportStatus.actioned)
                    WfButton.text(
                      label: l10n.moderationMarkActionedButton,
                      onPressed: () => controller.updateStatus(
                        report.id,
                        ReportStatus.actioned,
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  String _targetTypeLabel(AppLocalizations l10n, ReportTargetType type) =>
      switch (type) {
        ReportTargetType.route => l10n.moderationTargetTypeRoute,
        ReportTargetType.comment => l10n.moderationTargetTypeComment,
        ReportTargetType.user => l10n.moderationTargetTypeUser,
      };

  String _statusLabel(AppLocalizations l10n, ReportStatus status) =>
      switch (status) {
        ReportStatus.pending => l10n.moderationStatusPending,
        ReportStatus.reviewed => l10n.moderationStatusReviewed,
        ReportStatus.actioned => l10n.moderationStatusActioned,
      };
}
