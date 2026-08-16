import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:routes/features/auth/application/auth_providers.dart';
import 'package:routes/features/auth/presentation/sign_in_screen.dart';
import 'package:routes/features/auth/presentation/sign_up_screen.dart';
import 'package:routes/features/home/presentation/home_screen.dart';

const _signInPath = '/sign-in';
const _signUpPath = '/sign-up';
const _homePath = '/';

/// Uygulamanın rota tablosu ve korumalı rota (redirect guard) mantığı.
/// Oturum yoksa `/sign-in`'e, oturum varken `/sign-in`/`/sign-up`'a
/// gidilmeye çalışılırsa `/`'e yönlendirir — çıkış sonrası korumalı bir
/// ekrana deep link ile gidilemez (Sprint 1.1 kabul kriteri).
final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AuthRefreshNotifier(ref);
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
      return null;
    },
    routes: [
      GoRoute(
        path: _homePath,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: _signInPath,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: _signUpPath,
        builder: (context, state) => const SignUpScreen(),
      ),
    ],
  );
});

/// [authStateProvider] her değiştiğinde go_router'a "redirect'i tekrar
/// değerlendir" diye haber verir.
final class _AuthRefreshNotifier extends ChangeNotifier {
  /// [ref] üzerinden [authStateProvider]'ı dinlemeye başlar.
  _AuthRefreshNotifier(Ref ref) {
    ref.listen(authStateProvider, (previous, next) => notifyListeners());
  }
}
