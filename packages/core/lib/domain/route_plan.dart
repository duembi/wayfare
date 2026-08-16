import 'package:core/domain/lat_lng.dart';
import 'package:core/domain/route_segment.dart';
import 'package:meta/meta.dart';

/// RoutingPort.route'un başarılı sonucu — canlı editör önizlemesinin
/// (mesafe, süre, yükseklik) ve harita çiziminin dayandığı tek nesne.
@immutable
final class RoutePlan {
  /// [RoutePlan] oluşturur.
  const RoutePlan({
    required this.segments,
    required this.totalDistanceM,
    required this.totalDurationS,
    this.elevationGainM,
  });

  /// Ardışık waypoint çiftleri arasındaki, yola oturtulmuş bacaklar.
  final List<RouteSegment> segments;

  /// Tüm bacakların toplam mesafesi, metre.
  final double totalDistanceM;

  /// Tüm bacakların toplam tahmini süresi, saniye.
  final double totalDurationS;

  /// Toplam tırmanış, metre. Yükseklik verisi mevcut değilse `null`
  /// (ör. lokal geliştirme ortamındaki Valhalla tile setinde yükseklik
  /// verisi olmayabilir) — `0`'dan kasıtlı olarak ayrı tutulur, "düz rota"
  /// ile "veri yok" farklı şeylerdir.
  final double? elevationGainM;

  /// Bacakların uçtan uca birleştirilmiş tam çizgisi. Ardışık bacakların
  /// birleşim noktası aynı koordinat olduğundan tekrar eden nokta atlanır.
  List<LatLng> get fullPolyline {
    final points = <LatLng>[];
    for (final segment in segments) {
      final startIndex = points.isNotEmpty && segment.polyline.isNotEmpty
          ? 1
          : 0;
      points.addAll(segment.polyline.skip(startIndex));
    }
    return points;
  }
}
