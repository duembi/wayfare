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
- [ ] **`hotness`'ın TAM formülü** (`wilson_lower_bound(star_count, view_count) ×
      time_decay(age_hours)`) hâlâ uygulanmadı — Sprint 2.2'de `hotness DESC,
      created_at DESC` sıralaması + BASİTLEŞTİRİLMİŞ bir formül canlıya alındı
      (Hacker News gravity, doğrudan `star_count` üzerinden — bkz.
      `0005_social_signal.sql`'deki `recompute_route_hotness()`), çünkü
      `wilson_lower_bound`'un ihtiyaç duyduğu `view_count` (görüntülenme sayısı) hâlâ
      HİÇ TAKİP EDİLMİYOR. `view_count` eklenmesi kendi başına bir özellik (rota
      detay ekranı + görüntüleme sayacı) — o eklenince bu fonksiyon Wilson skorunu
      da içerecek şekilde genişletilmeli.
- [x] ~~`discover_routes` RPC'sinin sabit 15km arama yarıçapı~~ — Sprint 2.4'te
      çözüldü, `RoutesPort.discoverRoutes`'a `radiusM` parametresi + keşif
      ekranında 5/15/30/50km çip satırı eklendi.

## Faz 3, Sprint 3.1 — paralel altyapı turu, bilerek kapsam dışı bırakılanlar

- [ ] **GPX içe aktarmada dosya seçici `.gpx` uzantısına göre filtrelenmiyor** —
      `route_editor_screen.dart`'taki `file_picker` çağrısı şu an herhangi bir dosya
      tipini kabul ediyor, sadece içerik `parseGpx()`'e verilip başarısız olursa
      `GpxParseException` gösteriliyor. Kullanıcı deneyimi için dosya seçiciye
      `FileType.custom, allowedExtensions: ['gpx']` eklenmeli.
- [x] ~~Pusula/heading sensöründen harita döndürme (map rotation) yok~~ —
      çözüldü (`task/map-rotation`). `MapPort.setBearing(double)` +
      `MapLibreMapAdapter`'da `moveCamera(CameraUpdate.bearingTo(...))`,
      harita ekranında varsayılan KAPALI bir "yön takibi" FAB'ı,
      `smoothedHeadingProvider` sadece takip AÇIKKEN dinleniyor. Kalan
      bilinen sınırlama (manyetik sapma/declination telafisi) aşağıda ayrı
      madde.
- [ ] **Activity recognition / PDR (pedestrian dead reckoning) yok** — GPS sinyali
      zayıfken (tünel, yoğun bina arası) konum tahmini için düşünülmüştü, heading
      sensör çalışmasının kapsamı dışında bilerek bırakıldı. Gerçek bir ihtiyaç
      (kullanıcı şikayeti/veri) ortaya çıkmadan spekülatif olarak eklenmemeli.
- [x] ~~Arka plan konum (`BackgroundLocationPort`/`GeolocatorBackgroundLocationAdapter`)
      hazır ama HİÇBİR ekrana/controller'a bağlı değil~~ — kısmen çözüldü
      (`task/trip-recording`). `NavigationController.start()` artık
      `LocationPort` yerine `BackgroundLocationPort`'u dinliyor, "her
      zaman" izni best-effort isteniyor (red/hata navigasyonu ASLA
      engellemiyor — `positionStream()` kendi içinde foreground-only'e
      sessizce düşüyor). BİLİNEN SINIRLAMA (hâlâ fiziksel cihaz
      gerektiriyor): gerçek Android foreground-service bildirimi
      görünürlüğü, iOS'un arka planda GPS'i gerçekten canlı tutması, pil
      tüketimi, App Store'un arka plan konum incelemesi hiçbiri
      doğrulanmadı.

- [x] ~~"Navigasyonu başlat" giriş noktası yok~~ — çözüldü. Rota
      editöründe plan hazır olunca aktifleşen "Navigasyona başla" butonu
      `NavigationController.start(plan, mode: ...)` çağırıp
      `/navigation`'a `push` ediyor.
- [ ] **`NavRerouting` (10s rota-dışı zaman aşımı) otomatik testlerde
      tetiklenmiyor** — deterministik test etmek `NavigationController`'a
      sahte bir saat (fake clock) enjekte etmeyi gerektirir; reducer'ın kendi
      mantığı zaten `nav_reducer_test.dart`'ta kapsanıyor, controller'a bu
      ek yüzeyi şimdiden eklemek gerekçesiz bulundu.

- [ ] **Harita döndürmede manyetik sapma (declination) telafisi yok** —
      `HeadingPort`/`Heading.degrees` Android'de `TYPE_ROTATION_VECTOR`
      üzerinden MANYETİK kuzeye göre, iOS'ta `CLHeading.trueHeading`
      üzerinden COĞRAFİ (gerçek) kuzeye göre geliyor. Harita ekranındaki
      "yön takibi" özelliği (bkz. `map_screen.dart`, `MapPort.setBearing`)
      bu farkı düzeltmiyor — Android'de harita, konuma bağlı olarak
      (Türkiye'de tipik olarak birkaç derece) gerçek yönden sapmış
      dönebilir. Gerçek düzeltme ya konuma göre bir declination tablosu/API
      sorgusu ya da iki platformu adapter katmanında ortak bir kuzey
      referansına normalize etmek gerektirir — fiziksel cihazda
      doğrulanmadan yapılmamalı.
- [x] ~~Yeniden rotalama (reroute) sadece rotanın SON noktasına gidiyor,
      çoklu ara-nokta (via-waypoint) farkında değil~~ — çözüldü
      (`task/reroute-waypoints`). `start()`'ın imzasını değiştirmeye
      GEREK KALMADI: `RoutePlan.segments` zaten orijinal waypoint
      sınırlarını taşıyor (`n` waypoint için `n - 1` segment, bkz.
      `RouteSegment` doc'u), `NavigationController` bunu `_waypoints`
      alanında saklayıp `_reroute()`'ta `[güncel konum, ...kalan
      ara-noktalar, nihai varış]` ile çağırıyor. BİLİNEN SINIRLAMA
      (bilerek kapsam dışı): hangi ara-noktaların ÇOKTAN geçildiği
      izlenmiyor — her reroute TÜM orijinal ara-noktaları tekrar
      isteğe ekliyor (Valhalla en yakınını öne alacağından pratikte
      zararsız); ilerleme-bazlı budama ayrı bir iş.
- [x] ~~Başarısız reroute sonrası otomatik yeniden deneme yok~~ — çözüldü
      (`task/reroute-retry`). `packages/core`'daki saf `reduce()`'a
      DOKUNULMADI (sealed `NavState` üzerindeki exhaustive switch'leri
      etkilememek için) — yeniden deneme mantığı `NavigationController`'a
      (mobile/application) eklendi: `_dispatch`, `NavRerouting`'de
      KALINIRKEN gelen her `LocationTick`'te, son (başarısız) `_reroute()`
      denemesinin tetikleyici tick zamanından bu yana geçen süreyi
      `LocationTick.timestamp` üzerinden (DateTime.now() DEĞİL, aynı "saf
      zaman" prensibiyle) hesaplayıp yeni bir `kRerouteRetryThreshold`
      (15 sn) eşiğini aşınca `_reroute()`'u tekrar dener. Ayrı bir deneme
      SAYISI sınırı eklenmedi: eşik zaten ardışık denemeler arasına bir
      bekleme koyduğundan tick-başına Valhalla'yı dövme riski olmadan
      doğal bir hız sınırlaması sağlıyor.
- [ ] **`onRouteFraction` (varış özetindeki "rotanın %X'ini takip ettin")
      mesafe ağırlıklı değil, nokta-bazlı** — `track_matching.dart`
      bilerek basit tutuldu: her `TrackPoint`in rotaya dik mesafesi
      eşiğin altındaysa "rotada" sayılıyor, iki GPS örneği arasındaki
      uzun bir sapma boşluğu hafife alınabiliyor. GPS örnekleme aralığı
      zaten kabaca düzenli olduğundan pratikte önemli bir fark yaratması
      beklenmiyor — gerçek bir veri/şikayet olmadan mesafe ağırlıklı
      hesaba geçilmemeli.

## Faz 2, Sprint 2.3 — profil, bilerek kapsam dışı bırakılanlar
- [x] ~~Profil düzenleme ekranı yok~~ — Sprint 2.4'te çözüldü, `ProfilePort.
      updateProfile` + kendi profilinde düzenle ikonu/diyaloğu eklendi
      (`display_name`, RLS zaten `profiles_update_own` ile korumalıydı).
- [ ] **Avatar yükleme yok** — `avatar_url` her zaman `null`, `ProfileScreen` bir
      placeholder ikon gösteriyor. Supabase Storage entegrasyonu
      docs/01_MIMARI_VE_TEKNOLOJI.md'de Faz 4 kapsamında ("Rota fotoğrafı/videosu +
      Supabase Storage") — avatar yüklemeyi o zaman aynı altyapıyla ele almak mantıklı.
- [ ] **Profildeki rota listesi sayfalanmıyor** — `RoutesPort.getUserRoutes` tüm
      sonucu tek seferde döner (`LIMIT` yok). Mevcut veri hacminde sorun değil, çok
      rota üreten bir kullanıcı ortaya çıkarsa (ör. Faz 5'in AI rota üretimi sonrası)
      keyset sayfalamaya geçilmeli — `discover_routes`'un aynı gerekçeli notu.
