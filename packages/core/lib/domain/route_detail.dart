import 'package:core/domain/route_category.dart';
import 'package:core/domain/route_status.dart';
import 'package:core/domain/travel_mode.dart';
import 'package:meta/meta.dart';

/// Rota detay ekranının ihtiyaç duyduğu tam alan seti (Sprint 2.2) —
/// `RouteSummary`'nin süperseti sayılabilir ama keşif listesine özgü
/// alanları (kullanıcıya olan mesafe, önizleme GeoJSON'ı) TAŞIMAZ, onun
/// yerine detay ekranına özgü [description] ve [creatorId] taşır (bkz.
/// docs/01_MIMARI_VE_TEKNOLOJI.md §2.1 "iki geometri sütunu" gerekçesi —
/// tam geometri de sadece detay ekranında istenir, ama Sprint 2.2 kapsamı
/// bilerek harita önizlemesi olmadan sadece metin/metrik/sosyal alanlarla
/// sınırlı, bkz. docs/backlog.md).
@immutable
final class RouteDetail {
  /// [RouteDetail] oluşturur.
  const RouteDetail({
    required this.id,
    required this.creatorId,
    required this.creatorUsername,
    required this.title,
    required this.description,
    required this.status,
    required this.categories,
    required this.mode,
    required this.lengthM,
    required this.estDurationS,
    required this.elevationGainM,
    required this.starCount,
    required this.commentCount,
    required this.completionCount,
    required this.createdAt,
  });

  /// Rota kimliği.
  final String id;

  /// Oluşturan kullanıcının kimliği.
  final String creatorId;

  /// Oluşturan kullanıcının kullanıcı adı (Sprint 2.3 — profiline
  /// gidebilmek için) — silinmiş/eksik profil durumunda `null` olabilir.
  final String? creatorUsername;

  /// Başlık.
  final String title;

  /// Açıklama — girilmediyse `null`.
  final String? description;

  /// Yayın durumu — `draft` iken SADECE `creatorId` görebilir, ekranın
  /// "Yayınla" eylemini göstermesi için gerekli (bkz. `publishRoute`,
  /// `RoutesPort`).
  final RouteStatus status;

  /// Kategoriler.
  final List<RouteCategory> categories;

  /// Ulaşım modu.
  final TravelMode mode;

  /// Toplam uzunluk (metre).
  final double lengthM;

  /// Tahmini süre (saniye) — `null` olabilir.
  final int? estDurationS;

  /// Toplam tırmanış (metre) — `null` olabilir.
  final double? elevationGainM;

  /// Yıldız sayısı.
  final int starCount;

  /// Yorum sayısı.
  final int commentCount;

  /// Tamamlanma sayısı.
  final int completionCount;

  /// Oluşturulma zamanı.
  final DateTime createdAt;
}
