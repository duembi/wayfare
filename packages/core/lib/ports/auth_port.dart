import 'package:core/domain/domain.dart';

/// Kimlik doğrulama için port — `packages/adapters`'daki somut
/// implementasyon (bugün Supabase) bunun arkasında değişebilir.
abstract interface class AuthPort {
  /// Oturum durumu her değiştiğinde yayınlanır (giriş, çıkış, token
  /// yenileme). Oturum yoksa `null` yayınlanır.
  Stream<AuthUser?> authStateChanges();

  /// Şu anki kullanıcı; oturum yoksa `null`. Senkron, ağ çağrısı yapmaz.
  AuthUser? get currentUser;

  /// E-posta/şifre ile giriş yapar.
  Future<Result<AuthUser, AuthFailure>> signInWithEmail({
    required String email,
    required String password,
  });

  /// E-posta/şifre ile yeni hesap açar.
  Future<Result<AuthUser, AuthFailure>> signUpWithEmail({
    required String email,
    required String password,
  });

  /// Google OAuth akışıyla giriş yapar.
  Future<Result<AuthUser, AuthFailure>> signInWithGoogle();

  /// Apple Sign-In akışıyla giriş yapar (iOS'ta zorunlu — App Store kuralı).
  Future<Result<AuthUser, AuthFailure>> signInWithApple();

  /// Çıkış yapar; çağıran taraf (application katmanı) bunun ardından tüm
  /// lokal state'i temizlemekten sorumludur.
  Future<Result<void, AuthFailure>> signOut();

  /// Oturumu sessizce yenilemeyi dener. Başarısız olursa [SessionExpired]
  /// döner — kullanıcı yeniden giriş yapmalı.
  Future<Result<AuthUser, AuthFailure>> refreshSession();
}
