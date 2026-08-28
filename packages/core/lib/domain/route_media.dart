import 'package:meta/meta.dart';

/// Bir rotaya eklenmiş bir fotoğraf (Faz 4, Sprint 4.3) — `route_media`
/// tablosunun (bkz. `0013_route_media.sql`) domain karşılığı. Video henüz
/// desteklenmiyor (`media_type` sütunu bugün SADECE `'image'` kabul
/// ediyor) — bu yüzden burada ayrı bir `mediaType` alanı YOK, gelecekte
/// video eklenince bu tip genişletilmeli.
@immutable
final class RouteMedia {
  /// [RouteMedia] oluşturur.
  const RouteMedia({
    required this.id,
    required this.url,
    required this.sortOrder,
  });

  /// Medya kaydının kimliği — `deleteRouteMedia`'da kullanılır.
  final String id;

  /// Herkese açık görüntüleme URL'i (`route-media` bucket'ı public).
  final String url;

  /// Galeri sırası — küçükten büyüğe.
  final int sortOrder;
}
