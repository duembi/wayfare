import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// Görüntülenen liste takipçiler mi yoksa takip edilenler mi —
/// `FollowListController`'ın hangi `SocialPort` metodunu çağıracağını
/// belirler.
enum FollowListMode {
  /// `SocialPort.listFollowers`.
  followers,

  /// `SocialPort.listFollowing`.
  following,
}

/// `FollowListController`'ın family argümanı — hangi kullanıcının hangi
/// listesi. `==`/`hashCode` elle yazıldı (record kullanmadık: Riverpod 3
/// family'nin equality gereksinimi record'larla da çalışır ama bu proje
/// genelinde family argümanları hep isimlendirilmiş, kendi kendini
/// belgeleyen sınıflar — bkz. `RouteDetailController`, tutarlılık için
/// aynı desen).
@immutable
final class FollowListArgs {
  /// [FollowListArgs] oluşturur.
  const FollowListArgs({required this.userId, required this.mode});

  /// Listesi gösterilen profilin kullanıcı kimliği.
  final String userId;

  /// Takipçiler mi takip edilenler mi.
  final FollowListMode mode;

  @override
  bool operator ==(Object other) =>
      other is FollowListArgs && other.userId == userId && other.mode == mode;

  @override
  int get hashCode => Object.hash(userId, mode);
}

/// Takipçi/takip edilen liste ekranının durumu — `FeedState`'in AYNI
/// gerekçeli deseni: filtre yok, tek bir ilk yükleme + "daha fazla yükle".
@immutable
final class FollowListState {
  /// [FollowListState] oluşturur.
  const FollowListState({
    this.results = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.failure,
  });

  /// Boş bir liste — henüz hiçbir şey yüklenmedi.
  const FollowListState.initial()
    : results = const [],
      isLoading = true,
      isLoadingMore = false,
      hasMore = true,
      failure = null;

  /// En son başarılı sorgu sonucu.
  final List<FollowedUser> results;

  /// İLK sayfa için bir istek sürüyor mu.
  final bool isLoading;

  /// "Daha fazla yükle" isteği sürüyor mu.
  final bool isLoadingMore;

  /// Son sayfanın DOLU gelip gelmediği.
  final bool hasMore;

  /// En son isteğin hatası, varsa.
  final SocialFailure? failure;

  /// Alanları seçici olarak değiştiren bir kopya döner.
  FollowListState copyWith({
    List<FollowedUser>? results,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    SocialFailure? failure,
    bool clearFailure = false,
  }) {
    return FollowListState(
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}
