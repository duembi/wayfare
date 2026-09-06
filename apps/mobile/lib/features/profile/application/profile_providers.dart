import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/discovery/application/discovery_providers.dart';
import 'package:routes/features/profile/application/profile_state.dart';
import 'package:routes/features/route_detail/application/route_detail_providers.dart'
    show socialPortProvider;

/// [ProfilePort]'un somut implementasyonu.
final profilePortProvider = Provider<ProfilePort>((ref) {
  return SupabaseProfileAdapter(ref.watch(supabaseClientProvider));
});

/// bkz. [ProfileController]. `routeDetailControllerProvider`'daki gibi
/// family argümanı (userId) notifier'ın kurucusuna gider — bkz. o
/// dosyadaki gerçek Riverpod 3 API notunun aynısı.
///
/// [gerçek cihazda bulunan bug, düzeltildi] `autoDispose` — kasıtlı, plain
/// `NotifierProvider.family` kullanıldığında bir kullanıcı kendi profilini
/// görüntüleyip (ör. görünen adını düzenleyip) BAŞKA bir ekrana geçip yeni
/// bir rota oluşturduktan SONRA profiline GERİ dönünce, provider hâlâ
/// hafızada tutulan İLK ("henüz rota yokken") durumunu gösteriyordu — yeni
/// rota GÖRÜNMÜYORDU (uygulamayı yeniden başlatmadan). `autoDispose`,
/// ekrandan ayrılınca (son dinleyici kalkınca) provider'ı düşürür — ekrana
/// her GERÇEKTEN geri dönüşte `build()` YENİDEN çalışır, taze veri çeker.
// ignore: specify_nonobvious_property_types
final profileControllerProvider = NotifierProvider.autoDispose
    .family<ProfileController, ProfileState, String>(ProfileController.new);

/// Bir sayfada istenen rota sayısı — `DiscoveryController.
/// kDiscoveryPageSize`'ın AYNI gerekçeli karşılığı, profil rota listesi
/// için.
const kProfileRoutesPageSize = 20;

/// Profil ekranının durumunu yönetir: profil bilgisi + rota listesi
/// paralel yüklenir.
final class ProfileController extends Notifier<ProfileState> {
  /// [userId] — bu controller'ın gösterdiği profil.
  ProfileController(this.userId);

  /// Gösterilen profilin kullanıcı kimliği.
  final String userId;

  @override
  ProfileState build() {
    // bkz. DiscoveryController.build'in aynı gerekçeli notu — provider
    // henüz mount olmadan senkron `state =` yazmamak için microtask.
    unawaited(Future.microtask(_loadProfile));
    unawaited(Future.microtask(_loadRoutes));
    unawaited(Future.microtask(_loadFollowStatus));
    return const ProfileState.initial();
  }

  /// Faz 4, Sprint 4.1 — [userId]'nin çağıran tarafından takip edilip
  /// edilmediğini yükler. Kendi profilinde de çağrılır (zararsız — sonuç
  /// hiç okunmuyor, `ProfileScreen` takip butonunu zaten SADECE
  /// `isOwnProfile == false` iken gösteriyor) — ayrı bir "kendi profilin
  /// mi" dalı eklemek gereksiz karmaşıklık olurdu.
  Future<void> _loadFollowStatus() async {
    final result = await ref
        .read(socialPortProvider)
        .isFollowing(userId: userId);
    state = state.copyWith(isFollowing: result.valueOrNull ?? false);
  }

  Future<void> _loadProfile() async {
    final result = await ref
        .read(profilePortProvider)
        .getProfile(userId: userId);
    state = result.when(
      ok: (profile) => state.copyWith(
        profile: profile,
        isLoadingProfile: false,
        clearProfileFailure: true,
      ),
      err: (failure) =>
          state.copyWith(isLoadingProfile: false, profileFailure: failure),
    );
  }

  Future<void> _loadRoutes() async {
    final result = await ref
        .read(routesPortProvider)
        .getUserRoutes(
          userId: userId,
          // bkz. `DiscoveryController._search`'teki AYNI satırın
          // gerekçesi — `hasMoreRoutes` hesabı bu sabitle
          // karşılaştırıyor, port'un varsayılanına sessizce bağımlı
          // kalmamalı.
          // ignore: avoid_redundant_argument_values
          limit: kProfileRoutesPageSize,
        );
    state = result.when(
      ok: (routes) => state.copyWith(
        routes: routes,
        isLoadingRoutes: false,
        hasMoreRoutes: routes.length == kProfileRoutesPageSize,
        clearRoutesFailure: true,
      ),
      err: (failure) =>
          state.copyWith(isLoadingRoutes: false, routesFailure: failure),
    );
  }

  /// Backlog: "Profildeki rota listesi sayfalanmıyor" —
  /// `DiscoveryController.loadMore`'un AYNI gerekçeli deseni: mevcut
  /// [ProfileState.routes]'un SON öğesinden kurulan imleçle bir sonraki
  /// sayfayı ister ve listeye EKLER.
  Future<void> loadMoreRoutes() async {
    if (!state.hasMoreRoutes ||
        state.isLoadingMoreRoutes ||
        state.routes.isEmpty) {
      return;
    }
    state = state.copyWith(isLoadingMoreRoutes: true);

    final result = await ref
        .read(routesPortProvider)
        .getUserRoutes(
          userId: userId,
          // bkz. `_loadRoutes`'taki AYNI satırın gerekçesi.
          // ignore: avoid_redundant_argument_values
          limit: kProfileRoutesPageSize,
          cursor: UserRoutesCursor.fromLast(state.routes.last),
        );

    state = result.when(
      ok: (nextPage) => state.copyWith(
        routes: [...state.routes, ...nextPage],
        isLoadingMoreRoutes: false,
        hasMoreRoutes: nextPage.length == kProfileRoutesPageSize,
        clearRoutesFailure: true,
      ),
      err: (failure) => state.copyWith(
        isLoadingMoreRoutes: false,
        routesFailure: failure,
      ),
    );
  }

  /// Görünen adı günceller (backlog: "Profil düzenleme ekranı yok") —
  /// SADECE kendi profilini görüntülerken çağrılmalı (bkz.
  /// `ProfileScreen`'in düzenleme ikonunun sadece kendi profilinde
  /// gösterilmesi); `ProfilePort.updateProfile` bunu zaten RLS ile
  /// kendi kullanıcısına kısıtlıyor. Başarılıysa `state.profile`'ı
  /// sunucuya tekrar sormadan yerel olarak güncelliyoruz.
  Future<Result<void, ProfileFailure>> saveDisplayName(String value) async {
    final result = await ref
        .read(profilePortProvider)
        .updateProfile(displayName: value);
    final current = state.profile;
    if (result.isOk && current != null) {
      state = state.copyWith(profile: current.copyWith(displayName: value));
    }
    return result;
  }

  /// Profil fotoğrafını yükler (backlog: "Avatar yükleme yok") — AYNI
  /// gerekçeyle sadece kendi profilini görüntülerken çağrılmalı (bkz.
  /// [saveDisplayName]'in kendi doc'u). Başarılıysa yeni URL'i sunucuya
  /// tekrar sormadan yerel olarak güncelliyoruz.
  Future<Result<String, ProfileFailure>> uploadAvatar({
    required List<int> bytes,
    required String fileExtension,
  }) async {
    final result = await ref
        .read(profilePortProvider)
        .uploadAvatar(bytes: bytes, fileExtension: fileExtension);
    final current = state.profile;
    if (result.isOk && current != null) {
      state = state.copyWith(
        profile: current.copyWith(avatarUrl: result.valueOrNull),
      );
    }
    return result;
  }

  /// Takip durumunu tersine çevirir — `RouteDetailController.toggleStar`
  /// (Sprint 2.2) ile AYNI "anında doldur, arka planda gönder, hata
  /// olursa geri al" deseni (docs/01_MIMARI_VE_TEKNOLOJI.md Prensip 7).
  /// SADECE başkasının profilini görüntülerken çağrılmalı — kendi
  /// profilinde bir takip butonu YOK (`ProfileScreen`'in kendi kısıtı).
  Future<void> toggleFollow() async {
    final current = state.profile;
    if (current == null || state.isTogglingFollow) return;

    final wasFollowing = state.isFollowing;
    final delta = wasFollowing ? -1 : 1;
    state = state.copyWith(
      isFollowing: !wasFollowing,
      isTogglingFollow: true,
      profile: current.copyWith(
        followerCount: current.followerCount + delta,
      ),
      clearSocialFailure: true,
    );

    final social = ref.read(socialPortProvider);
    final result = wasFollowing
        ? await social.unfollowUser(userId: userId)
        : await social.followUser(userId: userId);

    state = result.when(
      ok: (_) => state.copyWith(isTogglingFollow: false),
      err: (failure) {
        final revertedProfile = state.profile;
        return state.copyWith(
          isFollowing: wasFollowing,
          isTogglingFollow: false,
          profile: revertedProfile?.copyWith(
            followerCount: revertedProfile.followerCount - delta,
          ),
          socialFailure: failure,
        );
      },
    );
  }

  /// Backlog: "Moderatör atama/kaldırma için bir admin aracı yok" —
  /// ÇAĞIRAN bir moderatörse, GÖRÜNTÜLENEN profili ([userId])
  /// moderatöre yükseltir/geri alır. `toggleFollow`'un AKSİNE optimistic
  /// DEĞİL (yetki reddi RLS'te sessizce SIFIR satır olarak dönüyor —
  /// `ProfilePort.setModerator`'ın doc'u — önce başarıyı doğrulayıp
  /// SONRA state'i güncellemek daha güvenli).
  Future<void> toggleModerator() async {
    final current = state.profile;
    if (current == null || state.isTogglingModerator) return;

    state = state.copyWith(
      isTogglingModerator: true,
      clearProfileFailure: true,
    );
    final result = await ref
        .read(profilePortProvider)
        .setModerator(userId: userId, isModerator: !current.isModerator);

    state = result.when(
      ok: (_) => state.copyWith(
        profile: current.copyWith(isModerator: !current.isModerator),
        isTogglingModerator: false,
      ),
      err: (failure) =>
          state.copyWith(isTogglingModerator: false, profileFailure: failure),
    );
  }
}
