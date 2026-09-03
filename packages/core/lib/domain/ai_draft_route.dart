import 'package:core/domain/travel_mode.dart';
import 'package:meta/meta.dart';

/// Moderatörün inceleyip yayınlayacağı/reddedeceği bir AI taslak rotası
/// (Faz 5, Sprint 5.4'ün tamamlanışı) — `routes_select_ai_draft_moderator`
/// RLS politikasının (`0021_ai_draft_moderation.sql`) döndürdüğü satırın
/// domain karşılığı. `RouteSummary`'den BİLEREK AYRI bir tip: keşif
/// listesinin alanlarının (hotness, star_count vb.) çoğu bir taslak için
/// anlamsız (henüz kimse yıldızlayamaz), bunun yerine [stops] gibi
/// moderatöre özgü bir alan taşıyor.
@immutable
final class AiDraftRoute {
  /// [AiDraftRoute] oluşturur.
  const AiDraftRoute({
    required this.id,
    required this.title,
    required this.description,
    required this.mode,
    required this.stops,
    required this.createdAt,
  });

  /// Rota kimliği.
  final String id;

  /// `ai-route-draft`'ın koyduğu yer tutucu BAŞLIK ya da
  /// `ai-route-narrate` gerçek bir LLM anlatısı üretmişse GERÇEK başlık
  /// (bkz. ADR-0010) — ikisi arasındaki fark [description]'ın `null`
  /// olup olmamasından anlaşılır.
  final String title;

  /// `ai-route-narrate`'in ürettiği açıklama — HENÜZ üretilmemişse `null`
  /// (ADR-0010'un kabul kriteri bir `ANTHROPIC_API_KEY` gerektiriyor).
  final String? description;

  /// Ulaşım modu.
  final TravelMode mode;

  /// Rotayı oluşturan POI'ler, ziyaret sırasına göre (`route_ai_pois`).
  final List<AiDraftStop> stops;

  /// Taslağın oluşturulma zamanı.
  final DateTime createdAt;
}

/// Bir [AiDraftRoute]'un tek bir durağı.
@immutable
final class AiDraftStop {
  /// [AiDraftStop] oluşturur.
  const AiDraftStop({
    required this.name,
    required this.category,
    required this.visitOrder,
  });

  /// POI adı — OSM'de hiç `name` etiketi yoksa `null` (bkz.
  /// `poi-ingest`'in `toRow`'u).
  final String? name;

  /// POI kategorisi (`museum`/`historic`/`cafe`/`natural` — bkz.
  /// `0016_poi_ingest.sql`'in `category` CHECK kısıtı). Ham DB değeri,
  /// ÇEVİRİ GEREKTİRMEZ — bu ekran SADECE moderatörler için, son
  /// kullanıcıya hiç gösterilmez.
  final String category;

  /// Ziyaret sırası (0-tabanlı).
  final int visitOrder;
}
