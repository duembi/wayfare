import 'package:core/domain/route_category.dart';
import 'package:core/domain/route_status.dart';
import 'package:core/domain/travel_mode.dart';
import 'package:meta/meta.dart';

/// Profil ekranının rota listesi için hafif bir özet (Sprint 2.3) —
/// `RouteSummary`'den (keşif listesine özgü `distanceM`/`previewGeoJson`
/// taşımıyor) ve `RouteDetail`'den (açıklama taşımıyor) farklı: [status]
/// taşıyor, çünkü SADECE burada anlamlı — keşif sorgusu zaten sadece
/// yayınlanmışları döner, ama kendi profilinde taslaklarını da görürsün.
@immutable
final class RouteListItem {
  /// [RouteListItem] oluşturur.
  const RouteListItem({
    required this.id,
    required this.title,
    required this.categories,
    required this.mode,
    required this.status,
    required this.lengthM,
    required this.starCount,
    required this.commentCount,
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

  /// Yayın durumu.
  final RouteStatus status;

  /// Toplam uzunluk (metre).
  final double lengthM;

  /// Yıldız sayısı.
  final int starCount;

  /// Yorum sayısı.
  final int commentCount;

  /// Oluşturulma zamanı.
  final DateTime createdAt;
}
