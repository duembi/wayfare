import 'package:core/domain/route_category.dart';
import 'package:core/domain/travel_mode.dart';
import 'package:meta/meta.dart';

/// Keşif listesindeki bir rotanın özeti (Sprint 2.1) — `discover_routes`
/// RPC'sinin döndürdüğü satırın domain karşılığı. Tam geometri/detay
/// BİLEREK yok: keşif listesi `geom_preview`'ı GeoJSON metni olarak taşır,
/// tam çözünürlüklü `geom` sadece detay ekranında (Faz 2'nin sonraki bir
/// sprint'i) istenecek — bkz. docs/01_MIMARI_VE_TEKNOLOJI.md §2.1 "iki
/// geometri sütunu" gerekçesi.
@immutable
final class RouteSummary {
  /// [RouteSummary] oluşturur.
  const RouteSummary({
    required this.id,
    required this.title,
    required this.categories,
    required this.mode,
    required this.lengthM,
    required this.estDurationS,
    required this.elevationGainM,
    required this.starCount,
    required this.commentCount,
    required this.completionCount,
    required this.distanceM,
    required this.previewGeoJson,
    required this.hotness,
    required this.finalScore,
    required this.createdAt,
  });

  /// Rota kimliği.
  final String id;

  /// Başlık.
  final String title;

  /// Kategoriler.
  final List<RouteCategory> categories;

  /// Ulaşım modu.
  final TravelMode mode;

  /// Toplam uzunluk (metre).
  final double lengthM;

  /// Tahmini süre (saniye) — Valhalla'dan, `null` olabilir.
  final int? estDurationS;

  /// Toplam tırmanış (metre) — `null` olabilir.
  final double? elevationGainM;

  /// Yıldız sayısı (denormalize, trigger ile bakımı yapılır).
  final int starCount;

  /// Yorum sayısı (denormalize).
  final int commentCount;

  /// Tamamlanma sayısı (denormalize).
  final int completionCount;

  /// Sorguda verilen konumdan bu rotanın başlangıç noktasına mesafe (metre).
  final double distanceM;

  /// Basitleştirilmiş önizleme geometrisi, GeoJSON metni olarak
  /// (`geom_preview`).
  final String previewGeoJson;

  /// Ham popülerlik skoru (bkz. `recompute_route_hotness()`,
  /// `0005_social_signal.sql`/`0008_route_view_count.sql`) — UI'da
  /// gösterilmez. Sıralama artık [finalScore]'a göre (bkz. onun doc'u);
  /// bu alan sadece bilgi amaçlı taşınıyor.
  final double hotness;

  /// Faz 4, Sprint 4.2 — kişiselleştirilmiş sıralama skoru
  /// (`0.5×hotness + 0.3×proximity_score + 0.2×affinity_score`, bkz.
  /// `0011_discover_personalization.sql`) — SORGUYA ÖZGÜ (konum/çağıranın
  /// kimliği), her istekte yeniden hesaplanır. UI'da gösterilmez, SADECE
  /// `DiscoverRoutesCursor.fromLast` ile bir sonraki sayfanın keyset
  /// imlecini kurmak için taşınır.
  final double finalScore;

  /// Oluşturulma zamanı.
  final DateTime createdAt;
}
