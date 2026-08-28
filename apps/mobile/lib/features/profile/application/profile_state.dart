import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// Profil ekranının tüm durumu (Sprint 2.3) — profil bilgisi ve rota
/// listesi ayrı ayrı yüklenir (RouteDetailState'in aynı gerekçeli deseni).
@immutable
final class ProfileState {
  /// [ProfileState] oluşturur.
  const ProfileState({
    this.profile,
    this.isLoadingProfile = false,
    this.profileFailure,
    this.routes = const [],
    this.isLoadingRoutes = false,
    this.isLoadingMoreRoutes = false,
    this.hasMoreRoutes = true,
    this.routesFailure,
  });

  /// Boş bir profil ekranı — henüz hiçbir şey yüklenmedi.
  const ProfileState.initial()
    : profile = null,
      isLoadingProfile = true,
      profileFailure = null,
      routes = const [],
      isLoadingRoutes = true,
      isLoadingMoreRoutes = false,
      hasMoreRoutes = true,
      routesFailure = null;

  /// Profil bilgisi — yüklenene kadar `null`.
  final Profile? profile;

  /// Profil bilgisi sürüyor mu.
  final bool isLoadingProfile;

  /// Profil bilgisi yüklenirken oluşan hata, varsa.
  final ProfileFailure? profileFailure;

  /// Kullanıcının rotaları, en yeniden en eskiye. RLS gereği çağıran
  /// kendi profiliyse taslaklar dahil, başkasınınsa sadece yayınlanmışlar
  /// (bkz. `RoutesPort.getUserRoutes`'un kendi doc'u).
  final List<RouteListItem> routes;

  /// Rota listesi sürüyor mu.
  final bool isLoadingRoutes;

  /// Backlog: "Profildeki rota listesi sayfalanmıyor" — keyset sayfalamaya
  /// geçildikten sonra eklenen "daha fazla yükle" isteği sürüyor mu (bkz.
  /// `ProfileController.loadMoreRoutes`).
  final bool isLoadingMoreRoutes;

  /// Son sayfanın DOLU gelip gelmediği — `false` ise sunucuda gösterilecek
  /// başka rota kalmadığı anlamına gelir (bkz. `DiscoveryState.hasMore`'un
  /// AYNI gerekçeli notu).
  final bool hasMoreRoutes;

  /// Rota listesi yüklenirken oluşan hata, varsa.
  final RoutesFailure? routesFailure;

  /// Alanları seçici olarak değiştiren bir kopya döner.
  ProfileState copyWith({
    Profile? profile,
    bool? isLoadingProfile,
    ProfileFailure? profileFailure,
    bool clearProfileFailure = false,
    List<RouteListItem>? routes,
    bool? isLoadingRoutes,
    bool? isLoadingMoreRoutes,
    bool? hasMoreRoutes,
    RoutesFailure? routesFailure,
    bool clearRoutesFailure = false,
  }) {
    return ProfileState(
      profile: profile ?? this.profile,
      isLoadingProfile: isLoadingProfile ?? this.isLoadingProfile,
      profileFailure: clearProfileFailure
          ? null
          : (profileFailure ?? this.profileFailure),
      routes: routes ?? this.routes,
      isLoadingRoutes: isLoadingRoutes ?? this.isLoadingRoutes,
      isLoadingMoreRoutes: isLoadingMoreRoutes ?? this.isLoadingMoreRoutes,
      hasMoreRoutes: hasMoreRoutes ?? this.hasMoreRoutes,
      routesFailure: clearRoutesFailure
          ? null
          : (routesFailure ?? this.routesFailure),
    );
  }
}
