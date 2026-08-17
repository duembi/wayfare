import 'package:core/domain/domain.dart';

/// Keşif listesi + rota detayı için sorgulama portu (Sprint 2.1-2.2) —
/// `packages/adapters`'daki somut implementasyon (bugün Supabase)
/// bunun arkasında değişebilir.
abstract interface class RoutesPort {
  /// Verilen konuma yakın, yayınlanmış rotaları — opsiyonel mod/kategori
  /// filtreleriyle — hotness sırasına göre döndürür.
  Future<Result<List<RouteSummary>, RoutesFailure>> discoverRoutes({
    required LatLng near,
    TravelMode? mode,
    Set<RouteCategory> categories = const {},
    int limit = 20,
    int offset = 0,
  });

  /// Tek bir rotanın detay ekranı için tam alan setini döndürür (Sprint
  /// 2.2). Rota bulunamazsa veya erişilemezse (RLS — başkasının taslağı)
  /// [RouteNotFound] döner.
  Future<Result<RouteDetail, RoutesFailure>> getRouteDetail({
    required String routeId,
  });
}
