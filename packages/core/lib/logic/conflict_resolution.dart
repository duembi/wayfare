/// Bir senkronizasyon çakışmasının hangi tarafla çözüleceği.
enum ConflictWinner {
  /// Cihazdaki (yerel) sürüm korunur.
  local,

  /// Sunucudaki sürüm korunur.
  server,
}

/// Sprint 1.4 çakışma politikası: **sunucu otoritedir** — `updatedAt`
/// karşılaştırmasıyla en yeni sürüm kazanır. Tek istisna: [isOwnActiveDraft]
/// `true` ise (kullanıcı O ANDA kendi taslağını düzenliyorsa) yerel sürüm
/// HER ZAMAN kazanır, sunucu ne kadar yeni olursa olsun — kullanıcının
/// önündeki düzenlemenin, arka planda başka bir cihazdan gelen bir
/// senkronla sessizce ezilmesini önlemek için.
///
/// `RouteEditorController`'ın outbox'a kuyrukladığı `'upsert_draft_route'`
/// işlemi bu fonksiyonu ÇAĞIRMAZ — o işlem taşınımı gereği her zaman
/// [isOwnActiveDraft] `true` olan tek bir senaryoyu temsil eder, sonucu
/// zaten [ConflictWinner.local] olacağından ekstra bir sunucu sorgusuna
/// gerek yok. Bu fonksiyon, Faz 2'de başka kullanıcıların rotalarını
/// `RoutesCache`'e çekerken (isOwnActiveDraft: false, gerçek bir çakışma
/// olasılığı var) kullanılacak genel politikadır — şimdiden yazılıp test
/// edildi ki o zaman yeniden icat edilmesin.
ConflictWinner resolveConflict({
  required DateTime localUpdatedAt,
  required DateTime serverUpdatedAt,
  required bool isOwnActiveDraft,
}) {
  if (isOwnActiveDraft) return ConflictWinner.local;
  return serverUpdatedAt.isAfter(localUpdatedAt)
      ? ConflictWinner.server
      : ConflictWinner.local;
}
