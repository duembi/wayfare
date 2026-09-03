import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/ai_drafts/presentation/ai_drafts_screen.dart';
import 'package:routes/features/auth/application/auth_providers.dart';
import 'package:routes/features/auth/presentation/sign_in_screen.dart';
import 'package:routes/features/auth/presentation/sign_up_screen.dart';
import 'package:routes/features/discovery/presentation/discovery_screen.dart';
import 'package:routes/features/feed/presentation/feed_screen.dart';
import 'package:routes/features/follow_list/application/follow_list_state.dart';
import 'package:routes/features/follow_list/presentation/follow_list_screen.dart';
import 'package:routes/features/location/application/location_providers.dart';
import 'package:routes/features/location/presentation/location_permission_screen.dart';
import 'package:routes/features/map/presentation/map_screen.dart';
import 'package:routes/features/moderation/presentation/moderation_screen.dart';
import 'package:routes/features/navigation/presentation/navigation_screen.dart';
import 'package:routes/features/notifications/presentation/notifications_screen.dart';
import 'package:routes/features/profile/presentation/profile_screen.dart';
import 'package:routes/features/route_detail/presentation/route_detail_screen.dart';
import 'package:routes/features/route_editor/presentation/route_editor_screen.dart';

const _signInPath = '/sign-in';
const _signUpPath = '/sign-up';
const _locationPermissionPath = '/location-permission';
const _homePath = '/';
const _routeEditorPath = '/route-editor';
const _discoveryPath = '/discover';
const _feedPath = '/feed';
const _moderationPath = '/moderation';
const _aiDraftsPath = '/ai-drafts';
const _notificationsPath = '/notifications';
const _routeDetailPath = '/route';
const _profilePath = '/profile';
const _navigationPath = '/navigation';

/// Uygulamanın rota tablosu ve korumalı rota (redirect guard) mantığı. İki
/// kademeli koruma: (1) oturum yoksa `/sign-in`'e, oturum varken
/// `/sign-in`/`/sign-up`'a gidilmeye çalışılırsa `/`'e (Sprint 1.1 kabul
/// kriteri); (2) oturum açık ama konum izni yoksa `/location-permission`'a,
/// izin verilince oradan `/`'e (Sprint 1.2).
final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouteGuardRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: _homePath,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      // İlk oturum çözümü sürerken (secure storage'dan okunuyor) henüz
      // yönlendirme yapma — mevcut rota kendi yükleniyor durumunu gösterir.
      if (authState.isLoading) return null;

      final isSignedIn = authState.value != null;
      final isAuthRoute =
          state.matchedLocation == _signInPath ||
          state.matchedLocation == _signUpPath;

      if (!isSignedIn && !isAuthRoute) return _signInPath;
      if (isSignedIn && isAuthRoute) return _homePath;
      if (!isSignedIn) return null;

      // Buradan itibaren oturum açık — konum izni kademesi.
      final locationStatus = ref
          .read(locationPermissionControllerProvider)
          .value;
      final locationGranted = locationStatus is LocationPermissionGranted;
      final isLocationRoute = state.matchedLocation == _locationPermissionPath;

      if (!locationGranted && !isLocationRoute) return _locationPermissionPath;
      if (locationGranted && isLocationRoute) return _homePath;
      return null;
    },
    routes: [
      GoRoute(path: _homePath, builder: (context, state) => const MapScreen()),
      GoRoute(
        path: _routeEditorPath,
        builder: (context, state) => const RouteEditorScreen(),
      ),
      GoRoute(
        path: _discoveryPath,
        builder: (context, state) => const DiscoveryScreen(),
      ),
      GoRoute(
        path: _feedPath,
        builder: (context, state) => const FeedScreen(),
      ),
      // Faz 4, Sprint 4.4 — yetki kontrolü tamamen RLS'te (bkz.
      // ModerationScreen'in dosya başı doc'u), burada AYRICA bir guard
      // yok — ProfileScreen zaten girişi SADECE Profile.isModerator iken
      // gösteriyor.
      GoRoute(
        path: _moderationPath,
        builder: (context, state) => const ModerationScreen(),
      ),
      // Faz 5, Sprint 5.4'ün tamamlanışı — AYNI desen: yetki kontrolü
      // tamamen RLS'te, burada AYRICA bir guard yok.
      GoRoute(
        path: _aiDraftsPath,
        builder: (context, state) => const AiDraftsScreen(),
      ),
      GoRoute(
        path: _notificationsPath,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '$_routeDetailPath/:id',
        builder: (context, state) =>
            RouteDetailScreen(routeId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '$_profilePath/:id',
        builder: (context, state) =>
            ProfileScreen(userId: state.pathParameters['id']!),
      ),
      // Backlog: "Takipçi/takip edilen LİSTESİ ekranı yok" — aynı
      // `FollowListScreen`, `args.mode` ile hangi listenin gösterileceğini
      // ayırt ediyor, iki ayrı widget yazmaya gerek kalmadı.
      GoRoute(
        path: '$_profilePath/:id/followers',
        builder: (context, state) => FollowListScreen(
          args: FollowListArgs(
            userId: state.pathParameters['id']!,
            mode: FollowListMode.followers,
          ),
        ),
      ),
      GoRoute(
        path: '$_profilePath/:id/following',
        builder: (context, state) => FollowListScreen(
          args: FollowListArgs(
            userId: state.pathParameters['id']!,
            mode: FollowListMode.following,
          ),
        ),
      ),
      GoRoute(
        path: _signInPath,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: _signUpPath,
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: _locationPermissionPath,
        builder: (context, state) => const LocationPermissionScreen(),
      ),
      // Faz 3: navigasyon ekranı. `NavigationScreen` hiçbir argüman
      // almıyor (bkz. o dosyanın doc'u) — `NavigationController.start`'ın
      // buraya girmeden ÖNCE çağrılmış olması bekleniyor.
      GoRoute(
        path: _navigationPath,
        builder: (context, state) => const NavigationScreen(),
      ),
    ],
  );
});

/// [authStateProvider] veya [locationPermissionControllerProvider]
/// değiştiğinde go_router'a "redirect'i tekrar değerlendir" diye haber
/// verir.
final class _RouteGuardRefreshNotifier extends ChangeNotifier {
  /// [ref] üzerinden ilgili provider'ları dinlemeye başlar.
  _RouteGuardRefreshNotifier(Ref ref) {
    ref
      ..listen(authStateProvider, (previous, next) => notifyListeners())
      ..listen(
        locationPermissionControllerProvider,
        (previous, next) => notifyListeners(),
      );
  }
}
