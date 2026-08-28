/// Bir raporun moderasyon durumu (Faz 4, Sprint 4.4) —
/// `reports.status`'un (bkz. `0014_moderation.sql`) check kısıtıyla
/// birebir eşleşir.
enum ReportStatus {
  /// Henüz incelenmedi.
  pending,

  /// Bir moderatör inceledi, henüz bir eylem alınmadı.
  reviewed,

  /// İnceleme sonucunda bir eylem alındı (ör. içerik kaldırıldı).
  actioned,
}
