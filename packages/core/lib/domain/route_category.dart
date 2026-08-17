/// Rota kategorisi. `infra/supabase/migrations/0003_routes.sql`'deki
/// `route_category` enum'ıyla birebir eşleşir.
enum RouteCategory {
  /// Doğa.
  nature,

  /// Kültür.
  culture,

  /// Moda.
  fashion,

  /// Sanat.
  art,

  /// Yemek.
  food,

  /// Tarih.
  history,

  /// Gece hayatı.
  nightlife,
}
