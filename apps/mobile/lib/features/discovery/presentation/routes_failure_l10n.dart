import 'package:core/core.dart';
import 'package:routes/l10n/app_localizations.dart';

/// [RoutesFailure]'ı kullanıcı dostu, yerelleştirilmiş bir metne çevirir.
/// Ham Postgrest/ağ hatası hiçbir ekranda doğrudan gösterilmez.
String routesFailureMessage(AppLocalizations l10n, RoutesFailure failure) {
  return switch (failure) {
    RoutesNetworkUnavailable() => l10n.discoveryFailureNetworkUnavailable,
    RouteNotFound() => l10n.routeDetailNotFound,
    UnknownRoutesFailure() => l10n.discoveryFailureUnknown,
  };
}
