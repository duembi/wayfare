import 'package:core/domain/domain.dart';

/// Keşif listesi + rota detayı + profil rota listesi için sorgulama portu
/// (Sprint 2.1-2.3) — `packages/adapters`'daki somut implementasyon
/// (bugün Supabase) bunun arkasında değişebilir.
abstract interface class RoutesPort {
  /// Verilen konuma yakın, yayınlanmış rotaları — opsiyonel mod/kategori
  /// filtreleriyle — hotness sırasına göre döndürür.
  ///
  /// [radiusM] arama yarıçapı (metre) — backlog: "discover_routes sabit
  /// 15km arama yarıçapı"; varsayılan, `discover_routes` RPC'sinin kendi
  /// varsayılanıyla (`0004_discover_routes.sql`'deki `p_radius_m`) aynı.
  Future<Result<List<RouteSummary>, RoutesFailure>> discoverRoutes({
    required LatLng near,
    TravelMode? mode,
    Set<RouteCategory> categories = const {},
    double radiusM = 15000,
    int limit = 20,
    int offset = 0,
  });

  /// Tek bir rotanın detay ekranı için tam alan setini döndürür (Sprint
  /// 2.2). Rota bulunamazsa veya erişilemezse (RLS — başkasının taslağı)
  /// [RouteNotFound] döner.
  Future<Result<RouteDetail, RoutesFailure>> getRouteDetail({
    required String routeId,
  });

  /// Verilen kullanıcının rotalarını, en yeniden en eskiye döner (Sprint
  /// 2.3, profil ekranı). RLS zaten doğru görünürlüğü sağlıyor —
  /// [userId] çağıranın kendisiyse taslaklar DAHİL, başkasıysa sadece
  /// yayınlanmışlar (bkz. `routes_select_published_or_own` politikası,
  /// `0003_routes.sql`) — bu metot ayrıca filtre uygulamıyor, sadece
  /// `creator_id`'ye göre sorguluyor.
  Future<Result<List<RouteListItem>, RoutesFailure>> getUserRoutes({
    required String userId,
  });
}
