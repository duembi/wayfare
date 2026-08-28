import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/moderation/application/moderation_state.dart';
import 'package:routes/features/route_detail/application/route_detail_providers.dart';

/// bkz. [ModerationController].
final moderationControllerProvider =
    NotifierProvider<ModerationController, ModerationState>(
      ModerationController.new,
    );

/// Moderasyon kuyruğu ekranının durumunu yönetir (Faz 4, Sprint 4.4) —
/// yetki kontrolü BURADA YAPILMIYOR, tamamen sunucu tarafında
/// (`reports_select_moderator`/`reports_update_moderator` RLS'i,
/// `SocialPort.listReports`'un kendi doc'u) — bu controller SADECE
/// SocialPort'un döndürdüğünü gösterir.
final class ModerationController extends Notifier<ModerationState> {
  @override
  ModerationState build() {
    unawaited(Future.microtask(_load));
    return const ModerationState.initial();
  }

  Future<void> _load() async {
    state = state.copyWith(isLoading: true);
    final result = await ref.read(socialPortProvider).listReports();
    state = result.when(
      ok: (reports) => state.copyWith(
        reports: reports,
        isLoading: false,
        clearFailure: true,
      ),
      err: (failure) => state.copyWith(isLoading: false, failure: failure),
    );
  }

  /// Bir raporun durumunu günceller — başarılıysa yerel listede o
  /// raporu YENİ durumuyla değiştirir (sunucuya tekrar sormadan).
  Future<void> updateStatus(String reportId, ReportStatus status) async {
    final result = await ref
        .read(socialPortProvider)
        .updateReportStatus(reportId: reportId, status: status);
    state = result.when(
      ok: (_) => state.copyWith(
        reports: [
          for (final report in state.reports)
            if (report.id == reportId)
              ModeratorReport(
                id: report.id,
                reporterUsername: report.reporterUsername,
                targetType: report.targetType,
                targetId: report.targetId,
                reason: report.reason,
                status: status,
                isOverdue: report.isOverdue,
                createdAt: report.createdAt,
              )
            else
              report,
        ],
        clearFailure: true,
      ),
      err: (failure) => state.copyWith(failure: failure),
    );
  }
}
