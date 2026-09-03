import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// AI taslakları ekranının durumu (Faz 5, Sprint 5.4'ün tamamlanışı) —
/// `ModerationState`'in AYNI gerekçeli deseni.
@immutable
final class AiDraftsState {
  /// [AiDraftsState] oluşturur.
  const AiDraftsState({
    this.drafts = const [],
    this.isLoading = false,
    this.failure,
  });

  /// Boş bir liste — henüz hiçbir şey yüklenmedi.
  const AiDraftsState.initial()
    : drafts = const [],
      isLoading = true,
      failure = null;

  /// Taslaklar — `listAiDrafts`'ın kendi sıralaması (en eskiden en yeniye).
  final List<AiDraftRoute> drafts;

  /// İlk yükleme sürüyor mu.
  final bool isLoading;

  /// En son isteğin hatası, varsa.
  final RoutesFailure? failure;

  /// Alanları seçici olarak değiştiren bir kopya döner.
  AiDraftsState copyWith({
    List<AiDraftRoute>? drafts,
    bool? isLoading,
    RoutesFailure? failure,
    bool clearFailure = false,
  }) {
    return AiDraftsState(
      drafts: drafts ?? this.drafts,
      isLoading: isLoading ?? this.isLoading,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}
