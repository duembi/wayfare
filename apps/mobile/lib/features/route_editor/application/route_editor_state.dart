import 'package:core/core.dart';
import 'package:meta/meta.dart';

/// Rota editörünün tüm UI durumu — waypoint'ler her zaman senkron mevcut,
/// [plan] ise Valhalla'dan asenkron gelir (debounce'lu, bkz.
/// `RouteEditorController`).
@immutable
final class RouteEditorState {
  /// [RouteEditorState] oluşturur.
  const RouteEditorState({
    required this.waypoints,
    required this.mode,
    this.title,
    this.plan,
    this.isRouting = false,
    this.routingFailure,
  });

  /// Boş bir editör — hiç waypoint yok, mod varsayılan yürüyüş.
  const RouteEditorState.initial()
    : waypoints = const [],
      mode = TravelMode.walk,
      title = null,
      plan = null,
      isRouting = false,
      routingFailure = null;

  /// Sırasıyla waypoint'ler.
  final List<Waypoint> waypoints;

  /// Ulaşım modu.
  final TravelMode mode;

  /// Kullanıcının henüz girmemiş olabileceği başlık.
  final String? title;

  /// En son başarılı Valhalla sonucu — yeni bir istek sürerken veya
  /// başarısız olduğunda bile ESKİ plan silinmez (harita çizgisi aniden
  /// kaybolmasın, kullanıcı bağlantı kesilirken bile son bilinen rotayı
  /// görsün).
  final RoutePlan? plan;

  /// Debounce sonrası Valhalla isteği sürüyor mu.
  final bool isRouting;

  /// En son Valhalla isteğinin hatası, varsa. Başarılı bir istek bunu
  /// temizler.
  final RoutingFailure? routingFailure;

  /// Alanları seçici olarak değiştiren bir kopya döner. `plan`/`title`/
  /// `routingFailure` `null` YAPMAK için `clearPlan`/`clearTitle`/
  /// `clearRoutingFailure` bayraklarını kullan — `copyWith(plan: null)` bu
  /// alanları DEĞİŞTİRMEZ (parametre verilmemiş kabul edilir), bu Dart'ta
  /// null-yapabilir alanlar için standart bir kısıt.
  RouteEditorState copyWith({
    List<Waypoint>? waypoints,
    TravelMode? mode,
    String? title,
    bool clearTitle = false,
    RoutePlan? plan,
    bool clearPlan = false,
    bool? isRouting,
    RoutingFailure? routingFailure,
    bool clearRoutingFailure = false,
  }) {
    return RouteEditorState(
      waypoints: waypoints ?? this.waypoints,
      mode: mode ?? this.mode,
      title: clearTitle ? null : (title ?? this.title),
      plan: clearPlan ? null : (plan ?? this.plan),
      isRouting: isRouting ?? this.isRouting,
      routingFailure: clearRoutingFailure
          ? null
          : (routingFailure ?? this.routingFailure),
    );
  }
}
