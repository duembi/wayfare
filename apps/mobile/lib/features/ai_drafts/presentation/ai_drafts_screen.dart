import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/ai_drafts/application/ai_drafts_providers.dart';
import 'package:routes/features/ai_drafts/application/ai_drafts_state.dart';
import 'package:routes/features/discovery/presentation/routes_failure_l10n.dart';
import 'package:routes/l10n/app_localizations.dart';

/// AI taslakları inceleme ekranı (Faz 5, Sprint 5.4'ün tamamlanışı) —
/// `ModerationScreen`'in AYNI gerekçeli deseni: yetki kontrolü TAMAMEN
/// sunucu tarafında (RLS) — bu ekrana giriş noktası (`ProfileScreen`)
/// zaten SADECE `Profile.isModerator` iken gösteriliyor, ama biri buraya
/// doğrudan bir deep link'le gelse bile RLS boş bir sonuç döndürür.
final class AiDraftsScreen extends ConsumerWidget {
  /// [AiDraftsScreen] oluşturur.
  const AiDraftsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(aiDraftsControllerProvider);
    final controller = ref.read(aiDraftsControllerProvider.notifier);

    ref.listen(aiDraftsControllerProvider, (previous, next) {
      final failure = next.failure;
      if (failure != null && failure != previous?.failure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(routesFailureMessage(l10n, failure))),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aiDraftsTitle)),
      body: _AiDraftsBody(state: state, l10n: l10n, controller: controller),
    );
  }
}

final class _AiDraftsBody extends StatelessWidget {
  const _AiDraftsBody({
    required this.state,
    required this.l10n,
    required this.controller,
  });

  final AiDraftsState state;
  final AppLocalizations l10n;
  final AiDraftsController controller;

  @override
  Widget build(BuildContext context) {
    if (state.isLoading && state.drafts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.failure != null && state.drafts.isEmpty) {
      return Center(child: Text(routesFailureMessage(l10n, state.failure!)));
    }
    if (state.drafts.isEmpty) {
      return Center(child: Text(l10n.aiDraftsEmptyHint));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(WfSpacing.md),
      itemCount: state.drafts.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: WfSpacing.sm),
      itemBuilder: (context, index) {
        final draft = state.drafts[index];
        return WfCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                draft.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: WfSpacing.sm),
              Text(draft.description ?? l10n.aiDraftsNoDescriptionHint),
              const SizedBox(height: WfSpacing.sm),
              Wrap(
                spacing: WfSpacing.sm,
                runSpacing: WfSpacing.sm,
                children: [
                  for (final stop in draft.stops)
                    WfChip(label: stop.name ?? stop.category),
                ],
              ),
              const SizedBox(height: WfSpacing.sm),
              Row(
                children: [
                  WfButton.text(
                    label: l10n.aiDraftsApproveButton,
                    onPressed: () =>
                        controller.moderate(draft.id, approve: true),
                  ),
                  WfButton.text(
                    label: l10n.aiDraftsRejectButton,
                    onPressed: () =>
                        controller.moderate(draft.id, approve: false),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
