import 'package:core/core.dart';
import 'package:routes/l10n/app_localizations.dart';

/// [ProfileFailure]'ı kullanıcı dostu, yerelleştirilmiş bir metne çevirir.
String profileFailureMessage(AppLocalizations l10n, ProfileFailure failure) {
  return switch (failure) {
    ProfileNetworkUnavailable() => l10n.profileFailureNetworkUnavailable,
    ProfileNotFound() => l10n.profileFailureNotFound,
    UnknownProfileFailure() => l10n.profileFailureUnknown,
  };
}
