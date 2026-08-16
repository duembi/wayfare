import 'package:core/core.dart';
// Supabase'in kendi `AuthUser` tipi (core'unkiyle isim çakışıyor) gizlendi —
// bu dosyada AuthUser her zaman core'un domain tipini işaret eder.
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

/// [AuthPort]'un Supabase Auth (GoTrue) implementasyonu.
///
/// Hata eşlemesi tahmine değil, yerel Supabase'e karşı gerçekten denenip
/// gözlenen `error_code` değerlerine dayanıyor: `invalid_credentials`,
/// `user_already_exists`, `weak_password`. `gotrue` paketinin kendi
/// `ErrorCode` enum'ı bunların bir kısmını (ör. `invalid_credentials`)
/// içermiyor — sunucunun döndürdüğü ham string ile eşleştiriliyor.
final class SupabaseAuthAdapter implements AuthPort {
  /// Verilen Supabase istemcisi üzerinden çalışan bir adapter oluşturur.
  const SupabaseAuthAdapter(this._client);

  final SupabaseClient _client;

  @override
  Stream<AuthUser?> authStateChanges() {
    return _client.auth.onAuthStateChange.map(
      (data) => _toAuthUser(data.session?.user),
    );
  }

  @override
  AuthUser? get currentUser => _toAuthUser(_client.auth.currentUser);

  AuthUser? _toAuthUser(User? user) {
    if (user == null) return null;
    return AuthUser(
      id: user.id,
      email: user.email ?? '',
      displayName: user.userMetadata?['display_name'] as String?,
    );
  }

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _guard(() async {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      return _requireUser(response.user);
    });
  }

  @override
  Future<Result<AuthUser, AuthFailure>> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    return _guard(() async {
      final response = await _client.auth.signUp(
        email: email,
        password: password,
      );
      return _requireUser(response.user);
    });
  }

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithGoogle() async {
    // Google Cloud Console'da OAuth client + Supabase Auth provider ayarı
    // yapılana kadar bilerek desteklenmiyor (bkz. Sprint 1.1 notu).
    return const Err(OAuthFailed());
  }

  @override
  Future<Result<AuthUser, AuthFailure>> signInWithApple() async {
    // Apple Developer hesabı + Sign in with Apple capability'si
    // yapılandırılana kadar bilerek desteklenmiyor.
    return const Err(OAuthFailed());
  }

  @override
  Future<Result<void, AuthFailure>> signOut() async {
    return _guard(() async {
      await _client.auth.signOut();
      return const Ok<void, AuthFailure>(null);
    });
  }

  @override
  Future<Result<AuthUser, AuthFailure>> refreshSession() async {
    return _guard(() async {
      final response = await _client.auth.refreshSession();
      return _requireUser(response.user);
    });
  }

  Result<AuthUser, AuthFailure> _requireUser(User? user) {
    final authUser = _toAuthUser(user);
    if (authUser == null) {
      return const Err(UnknownAuthFailure('Supabase null user döndürdü'));
    }
    return Ok(authUser);
  }

  Future<Result<T, AuthFailure>> _guard<T>(
    Future<Result<T, AuthFailure>> Function() action,
  ) async {
    try {
      return await action();
    } on AuthWeakPasswordException {
      return const Err(WeakPassword());
    } on AuthRetryableFetchException {
      return const Err(NetworkUnavailable());
    } on AuthSessionMissingException {
      return const Err(SessionExpired());
    } on AuthApiException catch (e) {
      return Err(_mapAuthApiException(e));
    } on AuthException catch (e) {
      return Err(UnknownAuthFailure(e.message));
    } on Object catch (e) {
      return Err(UnknownAuthFailure(e.toString()));
    }
  }

  AuthFailure _mapAuthApiException(AuthApiException e) {
    return switch (e.code) {
      'invalid_credentials' => const InvalidCredentials(),
      'user_already_exists' => const EmailAlreadyInUse(),
      'weak_password' => const WeakPassword(),
      'session_expired' || 'session_not_found' => const SessionExpired(),
      _ => UnknownAuthFailure(e.message),
    };
  }
}
