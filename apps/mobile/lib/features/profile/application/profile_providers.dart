import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/supabase_providers.dart';
import 'package:routes/features/discovery/application/discovery_providers.dart';
import 'package:routes/features/profile/application/profile_state.dart';

/// [ProfilePort]'un somut implementasyonu.
final profilePortProvider = Provider<ProfilePort>((ref) {
  return SupabaseProfileAdapter(ref.watch(supabaseClientProvider));
});

/// bkz. [ProfileController]. `routeDetailControllerProvider`'daki gibi
/// family argümanı (userId) notifier'ın kurucusuna gider — bkz. o
/// dosyadaki gerçek Riverpod 3 API notunun aynısı.
// ignore: specify_nonobvious_property_types
final profileControllerProvider =
    NotifierProvider.family<ProfileController, ProfileState, String>(
      ProfileController.new,
    );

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
    return const ProfileState.initial();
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
        .getUserRoutes(userId: userId);
    state = result.when(
      ok: (routes) => state.copyWith(
        routes: routes,
        isLoadingRoutes: false,
        clearRoutesFailure: true,
      ),
      err: (failure) =>
          state.copyWith(isLoadingRoutes: false, routesFailure: failure),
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
      state = state.copyWith(
        profile: Profile(
          id: current.id,
          username: current.username,
          displayName: value,
          avatarUrl: current.avatarUrl,
        ),
      );
    }
    return result;
  }
}
