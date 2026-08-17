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

- [ ] **`upsert_draft_route`'un "her zaman kendi aktif taslağı" varsayımı kodda
      GARANTİ EDİLMİYOR** (security-auditor bulgusu, 2026-08-17, ORTA — MEDIUM-HIGH/CRITICAL
      düzeltildikten sonra kalan tek çözülmemiş bulgu). `sync_providers.dart`'taki
      `_upsertDraftRoute`, `conflict_resolution.dart`'ın `resolveConflict()`'ini bilerek
      çağırmıyor çünkü `isOwnActiveDraft: true` olduğu varsayılıyor — ama bu varsayımın
      DOĞRU olduğunu hiçbir kod garanti etmiyor. `draftId` (`draft_id.dart`) cihaz başına
      SharedPreferences'ta üretiliyor, bu yüzden NORMAL yeni kurulumlarda iki cihaz farklı
      draftId alır (çakışma yok) — ama OS düzeyi yedekleme/geri yükleme (iOS iCloud/Android
      Auto Backup, ikisi de VARSAYILAN olarak açık) SharedPreferences + yerel Drift DB'yi
      (bekleyen outbox girdileri dahil) BİREBİR yeni bir cihaza taşıyabilir — bu durumda
      iki cihaz aynı draftId'yi paylaşır ve biri diğerinin daha yeni sunucu yazımını
      sessizce eski veriyle ezebilir. Not: `resolveConflict()`'i olduğu gibi çağırmak TEK
      BAŞINA hiçbir şey düzeltmez — fonksiyon `isOwnActiveDraft: true` iken zaten koşulsuz
      `ConflictWinner.local` döner, yani asıl kırık olan önerme bu bayrağın DOĞRULANMADAN
      varsayılması. Gerçek düzeltme iki parçalı:
      1. Upsert öncesi sunucudaki satırın `updated_at`'ini SELECT et, yerel taslağın kendi
         `updatedAt`'i (RouteDraftDatabase zaten tutuyor) ile karşılaştır — sunucu daha
         yeniyse (yani bu muhtemelen bir başka cihazın/oturumun yazımı), doğrudan üzerine
         yazmak yerine kullanıcıya sor ya da en azından logla/flagle.
      2. `route_drafts.sqlite` + draftId'nin tutulduğu SharedPreferences anahtarını OS
         yedeklemesinden HARİÇ TUT (Android: `<full-backup-content>` XML ile şifreli DB
         dosyalarını/`shared_prefs`'i dışla; iOS: ilgili dosyalara
         `NSURLIsExcludedFromBackupKey` işaretle) — sorunu KÖKÜNDEN, yedekten geri
         yüklenen bir cihazın hiç eski draftId/outbox durumu miras almamasını sağlayarak
         çözer, (1)'den daha kapsamlı ama native platform kodu gerektirir.
      Bilerek bu PR'da düzeltilmedi — (1) gerçek bir sunucu round-trip'i + dikkatli test
      gerektiriyor, (2) native Android/iOS proje dosyalarına dokunuyor; ikisi de mevcut,
      test edilmiş senkron akışını riske atmadan ayrı bir sprint'te ele alınmalı.

## Faz 2, Sprint 2.1 — keşif sorgusu, bilerek kapsam dışı bırakılanlar
- [ ] **`discover_routes` RPC'sinin sabit 15km arama yarıçapı** (`p_radius_m` varsayılanı,
      bkz. `0004_discover_routes.sql`) filtre akışında kullanıcıya hiç açık değil.
      Öneri: kategori çip'lerinin yanına bir mesafe slider'ı eklenmeli — Faz 2'nin
      sonraki bir sprint'inde, gerçek kullanıcı geri bildirimiyle (varsayılan 15km'nin
      şehir içi/kırsal kullanım için doğru olup olmadığı henüz bilinmiyor).
- [ ] **`discover_routes` basit `LIMIT/OFFSET` sayfalama kullanıyor**, keyset (`WHERE
      hotness < $son_görülen`) değil — mevcut veri hacminde (birkaç bin rota) sorun
      değil, ama OFFSET büyüdükçe Postgres'in atlanan satırları hâlâ tarayıp atması
      pahalılaşır. Gerçek kullanıcı verisiyle sayfa sayısı büyüdüğünde keyset'e
      geçilmeli.
- [ ] **Kişiselleştirme skoru uygulanmadı** (docs/01_MIMARI_VE_TEKNOLOJI.md §2.2:
      `final = 0.5×hotness + 0.3×proximity_score + 0.2×affinity_score`, ağırlıklar
      config'ten okunabilir, A/B test edilebilir). `affinity_score` sosyal grafiğe
      (takip edilenler, Faz 4) bağımlı — o olmadan yarım bir kişiselleştirme formülü
      kurmak gerçek sinyal taşımaz. Faz 4'ten sonra, gerçek `affinity_score` girdisi
      varken ele alınmalı.
- [ ] **`hotness`'ın gerçek formülü** (`wilson_lower_bound(star_count, view_count) ×
      time_decay(age_hours)`, saatte bir `pg_cron` ile toplu güncellenen) Sprint
      2.1'de YAZILMADI — `discover_routes` şimdilik `hotness DESC, created_at DESC`
      ile sıralıyor ama `hotness` sütunu herkeste 0 (`star_count`, yıldızlama Sprint
      2.2'de gelene kadar, hiç anlamlı veri taşımıyor; `view_count` sütunu da hiç
      yok). Sprint 2.2'de yıldızlama ile birlikte ele alınmalı — kullanıcı ile
      netleştirildi (bkz. bu sprint'in Claude Code oturumu).

## Faz 2, Sprint 2.3 — profil, bilerek kapsam dışı bırakılanlar
- [ ] **Profil düzenleme ekranı yok** — `profiles.username`/`display_name`/`avatar_url`
      RLS ile zaten kendi kullanıcısına açık (`profiles_update_own`, bkz.
      `0002_profiles.sql`), ama bunu değiştirecek bir UI hiç yazılmadı. Kullanıcı adı
      şu an sadece kayıt sırasında (`handle_new_user` trigger'ı) otomatik atanıyor.
      Faz 2'nin "kullanıcı profili" maddesi salt görüntüleme + rota listesi olarak
      yorumlandı, düzenleme ayrı bir iş.
- [ ] **Avatar yükleme yok** — `avatar_url` her zaman `null`, `ProfileScreen` bir
      placeholder ikon gösteriyor. Supabase Storage entegrasyonu
      docs/01_MIMARI_VE_TEKNOLOJI.md'de Faz 4 kapsamında ("Rota fotoğrafı/videosu +
      Supabase Storage") — avatar yüklemeyi o zaman aynı altyapıyla ele almak mantıklı.
- [ ] **Profildeki rota listesi sayfalanmıyor** — `RoutesPort.getUserRoutes` tüm
      sonucu tek seferde döner (`LIMIT` yok). Mevcut veri hacminde sorun değil, çok
      rota üreten bir kullanıcı ortaya çıkarsa (ör. Faz 5'in AI rota üretimi sonrası)
      keyset sayfalamaya geçilmeli — `discover_routes`'un aynı gerekçeli notu.
