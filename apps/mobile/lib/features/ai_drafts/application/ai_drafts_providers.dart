import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/ai_drafts/application/ai_drafts_state.dart';
import 'package:routes/features/discovery/application/discovery_providers.dart';

/// bkz. [AiDraftsController].
final aiDraftsControllerProvider =
    NotifierProvider<AiDraftsController, AiDraftsState>(
      AiDraftsController.new,
    );

/// AI taslakları ekranının durumunu yönetir (Faz 5, Sprint 5.4'ün
/// tamamlanışı) — `ModerationController`'ın AYNI deseni: yetki kontrolü
/// BURADA YAPILMIYOR, tamamen sunucu tarafında
/// (`routes_select_ai_draft_moderator`/`routes_update_ai_draft_moderator`
/// RLS'i) — bu controller SADECE `RoutesPort`'un döndürdüğünü gösterir.
final class AiDraftsController extends Notifier<AiDraftsState> {
  @override
  AiDraftsState build() {
    unawaited(Future.microtask(_load));
    return const AiDraftsState.initial();
  }

  Future<void> _load() async {
    state = state.copyWith(isLoading: true);
    final result = await ref.read(routesPortProvider).listAiDrafts();
    state = result.when(
      ok: (drafts) =>
          state.copyWith(drafts: drafts, isLoading: false, clearFailure: true),
      err: (failure) => state.copyWith(isLoading: false, failure: failure),
    );
  }

  /// Bir taslağı onaylar/reddeder — başarılıysa yerel listeden ÇIKARIR
  /// (onaylanan/reddedilen bir taslak artık BU listenin, "incelenecekler"
  /// kuyruğunun bir parçası değil — `ModerationController.updateStatus`'un
  /// aksine burada satırı GÜNCELLENMİŞ haliyle TUTMUYORUZ, çünkü bu ekran
  /// SADECE `status='draft'` olanları listeliyor).
  Future<void> moderate(String routeId, {required bool approve}) async {
    final result = await ref
        .read(routesPortProvider)
        .moderateAiDraft(routeId: routeId, approve: approve);
    state = result.when(
      ok: (_) => state.copyWith(
        drafts: [
          for (final draft in state.drafts)
            if (draft.id != routeId) draft,
        ],
        clearFailure: true,
      ),
      err: (failure) => state.copyWith(failure: failure),
    );
  }
}
