import 'package:core/core.dart';
import 'package:routes/l10n/app_localizations.dart';

/// [SocialFailure]'ı kullanıcı dostu, yerelleştirilmiş bir metne çevirir.
String socialFailureMessage(AppLocalizations l10n, SocialFailure failure) {
  return switch (failure) {
    SocialNetworkUnavailable() => l10n.socialFailureNetworkUnavailable,
    SocialActionNotAllowed() => l10n.socialFailureNotAllowed,
    UnknownSocialFailure() => l10n.socialFailureUnknown,
  };
}
