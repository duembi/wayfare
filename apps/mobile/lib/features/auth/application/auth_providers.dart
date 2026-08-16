import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/app/supabase_providers.dart';

/// Oturum durumunu ([AuthUser] ya da `null`) yayınlar. `go_router`'ın
/// redirect guard'ı ve splash ekranı bunu dinler — [AuthController]'ın
/// aksine burada "hangi ekran çağırdı" bilgisi yok, sadece ambient durum var.
final authStateProvider = StreamProvider<AuthUser?>((ref) {
  final authPort = ref.watch(authPortProvider);
  return authPort.authStateChanges();
});

/// Giriş/kayıt/çıkış gibi tek seferlik eylemler için controller. Sonuç
/// doğrudan çağıran ekrana [Result] olarak döner — ekran kendi hata
/// mesajını gösterir; [authStateProvider] ise ayrıca (stream üzerinden)
/// güncellenir.
///
/// `@riverpod` codegen'i BİLEREK kullanılmıyor — bkz. pubspec.yaml'daki not
/// (bu Flutter SDK'sında analyzer sürüm çakışması).
final authControllerProvider =
    NotifierProvider<AuthController, AsyncValue<void>>(AuthController.new);

/// bkz. [authControllerProvider].
final class AuthController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// E-posta/şifre ile giriş yapar.
  Future<Result<AuthUser, AuthFailure>> signIn({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    final result = await ref
        .read(authPortProvider)
        .signInWithEmail(email: email, password: password);
    state = _toAsyncValue(result);
    return result;
  }

  /// E-posta/şifre ile yeni hesap açar.
  Future<Result<AuthUser, AuthFailure>> signUp({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    final result = await ref
        .read(authPortProvider)
        .signUpWithEmail(email: email, password: password);
    state = _toAsyncValue(result);
    return result;
  }

  /// Çıkış yapar. Başarılıysa tüm auth-bağımlı provider'ları geçersiz kılar
  /// — Sprint 1.1 kabul kriteri: "çıkışta TÜM lokal state temizlensin".
  Future<Result<void, AuthFailure>> signOut() async {
    state = const AsyncLoading();
    final result = await ref.read(authPortProvider).signOut();
    if (result.isOk) {
      ref.invalidate(authStateProvider);
    }
    state = result.when(
      ok: (_) => const AsyncData(null),
      err: (failure) => AsyncError<void>(failure, StackTrace.current),
    );
    return result;
  }

  /// Oturumu sessizce yenilemeyi dener.
  Future<Result<AuthUser, AuthFailure>> refreshSession() async {
    final result = await ref.read(authPortProvider).refreshSession();
    if (result.isErr) {
      state = AsyncError<void>(result.failureOrNull!, StackTrace.current);
    }
    return result;
  }

  AsyncValue<void> _toAsyncValue<T>(Result<T, AuthFailure> result) {
    return result.when(
      ok: (_) => const AsyncData(null),
      err: (failure) => AsyncError<void>(failure, StackTrace.current),
    );
  }
}
