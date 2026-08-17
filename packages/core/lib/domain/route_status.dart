/// Bir rotanın yayın durumu. `routes.status` check kısıtıyla (bkz.
/// `0003_routes.sql`) birebir eşleşir. Client sadece `draft`/`published`
/// üretir — `flagged`/`removed` bir moderatör eyleminin sonucu (Faz 4'ün
/// moderasyon hattı, henüz yok), ama profil listesinde teorik olarak
/// karşılaşılabileceği için enum'da yer alıyor.
enum RouteStatus {
  /// Henüz yayınlanmadı, sadece sahibi görebilir.
  draft,

  /// Herkese açık.
  published,

  /// Bir rapor sonucu incelemeye alındı (Faz 4).
  flagged,

  /// Bir moderatör tarafından kaldırıldı (Faz 4).
  removed,
}
