import 'package:core/core.dart';
import 'package:routes/l10n/app_localizations.dart';

/// [RoutingFailure]'ı kullanıcı dostu, yerelleştirilmiş bir metne çevirir.
/// Ham Valhalla hatası (ör. "No suitable edges near location") hiçbir
/// ekranda doğrudan gösterilmez.
String routingFailureMessage(AppLocalizations l10n, RoutingFailure failure) {
  return switch (failure) {
    InvalidWaypoints() => l10n.routeEditorFailureInvalidWaypoints,
    NoRouteFound() => l10n.routeEditorFailureNoRouteFound,
    RoutingNetworkUnavailable() => l10n.routeEditorFailureNetworkUnavailable,
    UnknownRoutingFailure() => l10n.routeEditorFailureUnknown,
  };
}
