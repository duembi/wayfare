import 'package:core/domain/domain.dart';

/// Keşif listesi için rota sorgulama portu (Sprint 2.1) —
/// `packages/adapters`'daki somut implementasyon (bugün Supabase RPC)
/// bunun arkasında değişebilir.
// ignore: one_member_abstracts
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
}
