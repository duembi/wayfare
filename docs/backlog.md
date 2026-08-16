# Backlog — Faz dışı fikirler

> Kural: v1 kapsamı dışındaki her fikir koda değil, buraya gider.
> Faz geçişlerinde gözden geçirilir.

## Faz 6 — Ticarileşme (hukuki danışmanlık sonrası)
- [ ] Uygulama içi cüzdan (çift girişli defter) — **6493 s.K. e-para lisansı riski**
- [ ] **iyzico Pazaryeri** entegrasyonu ile rota yaratıcısına ödeme (marketplace payout,
      bkz. ADR-0007 — Stripe Türkiye'de kullanılamıyor)
- [ ] **RevenueCat** entegrasyonu — uygulama içi satın alma/abonelik varsa (ADR-0007)
- [ ] İşletme paneli (reklam veren arayüzü, web) — **Paddle** ile B2B faturalandırma
      (Merchant of Record, Türkiye'yi destekliyor — bkz. ADR-0008)
- [ ] Sponsorlu POI pin'leri + geofence tetikli sessiz bildirim
      (dokümandaki "pop-up reklam" yerine — bkz. 01_MIMARI §7.5)
- [ ] İndirim kuponu / QR doğrulama
- [ ] **İsim/marka kararının kesinleştirilmesi** (ADR-0006)

## Faz 7 — Platform genişleme
- [ ] Next.js web (SEO'lu keşif sayfaları)
- [ ] Flutter Web (giriş yapılmış panel)
- [ ] Wear OS / watchOS companion
- [ ] CarPlay / Android Auto
- [ ] AR navigasyon (kamera + ok overlay) — ertelenen "telefon dik → sokak görünümü"

## Değerlendirilecek
- [ ] Kullanıcı eklenen ikaz levhaları (Waze tarzı) — moderasyon yükü ağır
- [ ] Çevre ve Şehircilik Bakanlığı bağış entegrasyonu — **fraud teşviki yaratır**,
      önce anti-fraud katmanı (bkz. 01_MIMARI §5.3) tam olmalı
- [ ] Rota yarışmaları / rozetler / liderlik tablosu
- [ ] Strava / Komoot içe aktarma
- [ ] Sesli rota anlatımı (audio guide)
- [ ] Erişilebilir rota filtresi (OSM tekerlekli sandalye/yüzey/eğim verisi) —
      **erken çekilebilir, gerçek bir niş ve farklılaştırıcı**

## Rakip analizi (incelenecek)
- [ ] **YOWAY** — kişisel sesli rehber, tercihlere göre kişiselleştirilmiş rota üretimi.
      Faz 5 fikrinin çalışan versiyonu
- [ ] **Seyyah Travel Guide for Turkey** — 81 ilde kullanıcı içerikli gezi rehberi,
      mekan ekleme, puan sistemi. Türkiye pazarında en yakın rakip
- [ ] AllTrails, Komoot, Polarsteps, Footpath Route Planner
- [ ] Strava segment özelliği (sosyal sinyal mekaniği için)

## Teknik borç

- [ ] **CI'da hardcoded string kontrolü** (Ç6, i18n) — şu an hiçbir otomatik kontrol yok,
      sadece disiplin. İki seçenek değerlendirildi, ikisi de bilerek şimdi eklenmedi çünkü
      false-positive riski yüksek (debug log'ları, asset path'leri, semantic label'lar,
      format string'leri gibi meşru ham string'leri de yakalar) ve custom_lint altyapısı
      henüz kurulu değil (bkz. Ç2 notu — flutter-import yasağı için de custom_lint yerine
      analyzer kuralı tercih edildi):
      1. **custom_lint kuralı** — `Text(...)`, `Text.rich(...)`, `SelectableText(...)`,
         `AppBar(title: ...)` gibi widget'lara doğrudan `StringLiteral` geçilmesini yasakla,
         `lib/l10n/` hariç. En doğru çözüm ama bir custom_lint paketi yazmak gerekiyor.
      2. **CI'da grep tabanlı kontrol** — `rg "Text\(['\"]" lib/ --glob '!lib/l10n/**'` gibi
         bir adım. Hızlı ama kaba; format string'leri ve zaten-yasal ham string'leri
         (ör. `Text('•')` gibi ayraçlar) manuel istisna listesine almak gerekir.
      Öneri: (1)'i Faz 1'de gerçek ekranlar gelince, custom_lint zaten başka bir sebeple
      (ör. Riverpod lint kuralları) kurulacaksa aynı pakete ekle.
