/// Ulaşım modu. `infra/supabase/migrations/0003_routes.sql`'deki
/// `travel_mode` enum'ıyla birebir eşleşir — 'car'/'transit' YOK
/// (CLAUDE.md §1 "navigasyon uygulaması değildir").
enum TravelMode {
  /// Yürüyüş.
  walk,

  /// Bisiklet.
  bike,

  /// Elektrikli scooter.
  scooter,
}
