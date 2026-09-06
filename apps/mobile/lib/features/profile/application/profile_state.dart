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
    this.isFollowing = false,
    this.isTogglingFollow = false,
    this.socialFailure,
    this.isTogglingModerator = false,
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
      routesFailure = null,
      isFollowing = false,
      isTogglingFollow = false,
      socialFailure = null,
      isTogglingModerator = false;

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

  /// Faz 4, Sprint 4.1 — çağıranın bu profili takip edip etmediği. Sadece
  /// başkasının profilinde anlamlı (`ProfileScreen` takip butonunu SADECE
  /// `isOwnProfile == false` iken gösteriyor), ama kendi profilinde de
  /// zararsızca yükleniyor (bkz. `ProfileController._loadFollowStatus`).
  final bool isFollowing;

  /// Bir `followUser`/`unfollowUser` isteği sürüyor mu — `RouteDetailState.
  /// isTogglingStar`'ın AYNI gerekçeli deseni.
  final bool isTogglingFollow;

  /// Takip işleminden kaynaklanan hata, varsa.
  final SocialFailure? socialFailure;

  /// Backlog: "Moderatör atama/kaldırma için bir admin aracı yok" — bir
  /// `setModerator` isteği sürüyor mu. Hata `profileFailure`'a yazılır
  /// (ayrı bir alan gerekmiyor, `ProfilePort.setModerator`'ın dönüş tipi
  /// zaten `ProfileFailure`).
  final bool isTogglingModerator;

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
    bool? isFollowing,
    bool? isTogglingFollow,
    SocialFailure? socialFailure,
    bool clearSocialFailure = false,
    bool? isTogglingModerator,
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
      isFollowing: isFollowing ?? this.isFollowing,
      isTogglingFollow: isTogglingFollow ?? this.isTogglingFollow,
      socialFailure: clearSocialFailure
          ? null
          : (socialFailure ?? this.socialFailure),
      isTogglingModerator: isTogglingModerator ?? this.isTogglingModerator,
    );
  }
}
