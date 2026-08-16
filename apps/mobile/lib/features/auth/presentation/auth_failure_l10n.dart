import 'package:core/core.dart';
import 'package:routes/l10n/app_localizations.dart';

/// [AuthFailure]'ı kullanıcı dostu, yerelleştirilmiş bir metne çevirir. Ham
/// Supabase/sağlayıcı hatası hiçbir ekranda doğrudan gösterilmez.
String authFailureMessage(AppLocalizations l10n, AuthFailure failure) {
  return switch (failure) {
    InvalidCredentials() => l10n.authFailureInvalidCredentials,
    EmailAlreadyInUse() => l10n.authFailureEmailAlreadyInUse,
    WeakPassword() => l10n.authFailureWeakPassword,
    NetworkUnavailable() => l10n.authFailureNetworkUnavailable,
    SessionExpired() => l10n.authFailureSessionExpired,
    OAuthFailed() => l10n.authFailureOAuthFailed,
    UnknownAuthFailure() => l10n.authFailureUnknown,
  };
}
