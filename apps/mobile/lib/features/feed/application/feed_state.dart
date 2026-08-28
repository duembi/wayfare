import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// Takip akışı ekranının durumu (Faz 4, Sprint 4.2) —
/// `DiscoveryState`'in AYNI gerekçeli deseni, filtre alanları OLMADAN
/// (akışın kendine özgü bir filtresi yok, sadece "takip ettiklerim").
@immutable
final class FeedState {
  /// [FeedState] oluşturur.
  const FeedState({
    this.results = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.failure,
  });

  /// Boş bir akış — henüz hiçbir şey yüklenmedi.
  const FeedState.initial()
    : results = const [],
      isLoading = true,
      isLoadingMore = false,
      hasMore = true,
      failure = null;

  /// En son başarılı sorgu sonucu — `DiscoveryState.results`'ın AYNI
  /// gerekçeli notu: yeni bir sorgu sürerken bile ESKİ sonuç silinmez.
  final List<RouteSummary> results;

  /// İLK sayfa için bir `getFollowingFeed` isteği sürüyor mu.
  final bool isLoading;

  /// "Daha fazla yükle" isteği sürüyor mu (bkz. `FeedController.loadMore`).
  final bool isLoadingMore;

  /// Son sayfanın DOLU gelip gelmediği — `DiscoveryState.hasMore`'un AYNI
  /// gerekçeli notu.
  final bool hasMore;

  /// En son isteğin hatası, varsa.
  final RoutesFailure? failure;

  /// Alanları seçici olarak değiştiren bir kopya döner.
  FeedState copyWith({
    List<RouteSummary>? results,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    RoutesFailure? failure,
    bool clearFailure = false,
  }) {
    return FeedState(
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}
