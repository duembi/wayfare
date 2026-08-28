import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// Moderasyon kuyruğu ekranının durumu (Faz 4, Sprint 4.4) —
/// `DiscoveryState`'in AYNI gerekçeli deseni, filtre YOK.
@immutable
final class ModerationState {
  /// [ModerationState] oluşturur.
  const ModerationState({
    this.reports = const [],
    this.isLoading = false,
    this.failure,
  });

  /// Boş bir kuyruk — henüz hiçbir şey yüklenmedi.
  const ModerationState.initial()
    : reports = const [],
      isLoading = true,
      failure = null;

  /// Raporlar — `listReports`'un kendi sıralaması (önce süresi geçmişler,
  /// sonra en eskiden en yeniye).
  final List<ModeratorReport> reports;

  /// İlk yükleme sürüyor mu.
  final bool isLoading;

  /// En son isteğin hatası, varsa.
  final SocialFailure? failure;

  /// Alanları seçici olarak değiştiren bir kopya döner.
  ModerationState copyWith({
    List<ModeratorReport>? reports,
    bool? isLoading,
    SocialFailure? failure,
    bool clearFailure = false,
  }) {
    return ModerationState(
      reports: reports ?? this.reports,
      isLoading: isLoading ?? this.isLoading,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}
