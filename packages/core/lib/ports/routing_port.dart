import 'package:core/domain/domain.dart';

/// Rota hesaplama için port (Sprint 1.3) — `packages/adapters`'daki somut
/// implementasyon (bugün Valhalla) bunun arkasında değişebilir.
//
// Tek metotlu olması kasıtlı: CLAUDE.md §5 Ports & Adapters deseni gereği
// vendor değişimi (Valhalla → GraphHopper gibi) tek bir sınıfı değiştirmekle
// sınırlı kalmalı — top-level fonksiyona indirgemek bu sınır çizgisini yok
// eder.
// ignore: one_member_abstracts
abstract interface class RoutingPort {
  /// Verilen waypoint'leri, sırayla, yol/patika ağına oturtulmuş bir rotaya
  /// dönüştürür. En az 2 waypoint gerekir.
  Future<Result<RoutePlan, RoutingFailure>> route({
    required List<Waypoint> waypoints,
    required TravelMode mode,
  });
}
