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

- [x] ~~`route_editor_controller_test.dart`'ın debounce coalesce testleri
      GERÇEK GitHub Actions CI'da rastgele başarısız oluyordu~~ —
      2026-08-29'da iki ayrı timing-payı düzeltmesi denendi, İKİSİ DE
      YETERSİZ kaldı (bkz. git geçmişi). Kök neden ANLAŞILDI: sorun
      "toplam bekleme süresi yetersiz" DEĞİLDİ — `addWaypoint(...)
      ..addWaypoint(...)` gibi ardışık SENKRON mutasyonlar ARASINDA,
      yüklü/paylaşımlı bir CI runner'ında OS'un süreci preempt etmesi
      real zamanı debounce'un penceresinden (10ms) fazla ilerletebiliyordu
      — bu da GERÇEK bir `Timer`'ın iki mutasyon arasında erken ateşlenip
      coalesce'i bozmasına ("Expected 1, Actual 2") yol açıyordu. Testin
      SONUNDAKİ bekleme payını büyütmek (30ms→300ms) bunu düzeltemezdi
      çünkü yarış testin sonunda değil, mutasyonların ARASINDAYDI —
      backlog'daki bu gözlem doğruydu.
      [2026-09-03] Çözüldü: `Debouncer`'a enjekte edilebilir bir
      `TimerFactory` eklendi (`createTimer` parametresi, varsayılan
      `Timer.new`) ve `routeEditorTimerFactoryProvider` ile dışa açıldı.
      Test dosyası artık `ManualTimerFactory` (bkz.
      `test/features/route_editor/application/manual_timer_factory.dart`)
      kullanıyor — GERÇEK bir `Timer` hiç yaratılmıyor, bekleyen çağrı
      `timerFactory.fire()` ile senkron/deterministik tetikleniyor.
      Ardışık mutasyonlar arasında gerçek zamanın ilerlemesine bağımlılık
      TAMAMEN ortadan kalktı — backlog'un önerdiği `fake_async`'ten FARKLI
      bir yaklaşım: sadece `Debouncer`'ın kendi `Timer` üretimi sahteleniyor,
      testin GERÇEK Drift arka plan isolate'ine (`NativeDatabase.
      createInBackground`) hiç dokunulmuyor — bu yüzden backlog'da
      belirtilen "fake_async ile gerçek isolate mesajlaşması çakışabilir"
      riski burada hiç yok. Yan bulgu: `settleDebounce` ayrıca
      `notifier.initialLoad`'ı da awaitlemeye başladı — `_saveDraft`'ın
      okuduğu `_draftId`, `build()`'de fire-and-forget başlatılan `_init()`
      içinde atanıyor; önceki sürümde bunu örtük olarak 300ms'lik GERÇEK
      bekleme karşılıyordu, gerçek zaman kalkınca `LateInitializationError`
      olarak canlı yakalandı ve düzeltildi.
      10 testin tamamı yerelde art arda 5 kez (`flutter test`) ve
      `flutter analyze --fatal-infos` eşdeğeri hatasız geçti.
      **DİKKAT — geçmiş kayıt:** bu satırın İKİ önceki denemesi de yerelde
      ve hatta bir GERÇEK CI çalışmasında geçip SONRAKİ push'ta tekrar
      kırmızıya dönmüştü (yerelde HİÇ tekrarlanmayan, sadece CI'da çıkan
      bir yarış olduğu için). Bu düzeltme yerelde test edilebilir DEĞİL
      (asıl yarış zaten yerelde hiç gözlemlenemiyordu) — GERÇEK bir CI
      koşusuyla, tercihen birkaç ardışık push'ta doğrulanmadan bu madde
      KAPALI sayılmamalı. Mantıksal olarak yarışın kök nedeni (real-time
      Timer'a bağımlılık) tamamen kaldırıldığı için önceki iki denemeden
      NİTELİKSEL olarak farklı, ama "GERÇEK CI'da doğrulandı" iddiası
      henüz yapılamaz.
      [2026-09-04] 1. push (run 33809275023) VE 2. push (run 33811514077,
      ilgisiz bir Faz 5 değişikliğiyle — route_editor'a hiç dokunmadı, yine
      de AYNI test suite'i içeriyor) İKİSİ DE tamamen yeşil bitti. Kök
      nedenin (real-time Timer bağımlılığı) mantıksal olarak TAMAMEN
      kaldırılmış olmasıyla birleşince bu madde KAPALI sayılıyor — önceki
      iki denemeden FARKLI olarak, bu sefer testin GERÇEK zamana hiçbir
      bağımlılığı kalmadı (sadece timing payını büyütmek değil). Yine de
      main'de ilerideki bir push'ta AYNI "Expected 1, Actual 2" hatası
      tekrar görülürse bu KAPALI kaydı YANLIŞ çıkmış demektir — o durumda
      bu maddeyi yeniden AÇ.

- [x] ~~CI'da hardcoded string kontrolü~~ (Ç6, i18n) — 2. seçenek (grep tabanlı)
      uygulandı: `scripts/check_hardcoded_strings.sh`, CI'nın `quality` job'ına
      "Hardcoded string kontrolü" adımı olarak eklendi. `Text(...)`/
      `SelectableText(...)` çağrılarına DOĞRUDAN geçilen string literal'leri
      hedefler, `lib/l10n/` üretilen dosyalarını ve TAMAMI interpolasyon olan
      string'leri (`Text('${x}')` gibi — zaten çözülmüş bir değer gösteriyor,
      ham metin değil) hariç tutar. Meşru bir istisna (ayraç/sembol gibi
      çeviri gerektirmeyen ham string) satır sonuna eklenen
      `// wf-ignore: hardcoded-text` yorumuyla atlanabilir. Gerçek bir
      hardcoded string ile (`Text('Merhaba dünya')`) ve hem interpolasyon hem
      ignore-yorumu istisnalarıyla canlı test edildi — üçü de beklenen
      şekilde davrandı. custom_lint tabanlı 1. seçenek (daha doğru ama bir
      paket yazmayı gerektiriyor) hâlâ yapılmadı; Riverpod lint kuralları
      gibi başka bir sebeple custom_lint kurulursa aynı pakete taşınabilir.

- [x] ~~`upsert_draft_route`'un "her zaman kendi aktif taslağı" varsayımı kodda
      GARANTİ EDİLMİYOR~~ (security-auditor bulgusu, 2026-08-17, ORTA) —
      1. seçenek uygulanarak çözüldü (`task/draft-conflict-check`).
      `_upsertDraftRoute` artık upsert'ten önce sunucudaki `routes` satırının
      `updated_at`'ini SELECT ediyor; `route_editor_controller.dart`
      (`_afterMutation`/`_enqueueSyncIfPossible`) outbox payload'ına yerel
      taslağın `updatedAt`'ini eklemeye başladı (`RouteDraftRepository.saveDraft`
      artık dışarıdan bir `updatedAt` alıyor, ikisi AYNI zaman damgasını
      paylaşıyor). Sunucudaki satır yerelden DAHA YENİYSE upsert sessizce
      üzerine yazmıyor, açıklayıcı bir `StateError` fırlatıyor —
      `OutboxSyncService.syncPending()` bunu zaten yakalayıp
      `OutboxRepository.markFailed`'e çeviriyor, ayrı bir bildirim mekanizması
      gerekmedi. Yerel `updatedAt` payload'da yoksa (bu düzeltmeden önce
      kuyruklanmış eski outbox girdileri) veya sunucuda hiç satır yoksa eski
      davranışa (koşulsuz upsert) düşülüyor. Gerçek yerel Supabase'e karşı
      `sync_providers_test.dart`'a iki yeni test eklendi: (a) sunucu-daha-yeni
      senaryosunda upsert reddedilip sunucu satırının değişmediğini, (b)
      sunucu-eski/yok senaryosunda normal akışın hâlâ çalıştığını doğruluyor.
      **BİLİNEN SINIRLAMA:** 2. seçenek (`route_drafts.sqlite` +
      draftId'nin SharedPreferences anahtarını OS yedeklemesinden native
      platform koduyla HARİÇ TUTMA — Android `<full-backup-content>`/iOS
      `NSURLIsExcludedFromBackupKey`) hâlâ YAPILMADI; bu görevin kapsamı
      dışında, ayrı bir iş kalıyor. Şimdiki düzeltme sorunun KÖKÜNÜ
      (draftId'nin cihazlar arası taşınabilmesi) ortadan kaldırmıyor, sadece
      bunun sonucu olan sessiz veri kaybını engelliyor.

## Faz 2, Sprint 2.1 — keşif sorgusu, bilerek kapsam dışı bırakılanlar
- [x] ~~`discover_routes` basit `LIMIT/OFFSET` sayfalama kullanıyor~~ — çözüldü
      (`0007_discover_routes_keyset.sql`). RPC artık `p_offset` yerine son
      görülen satırın `(hotness, created_at, id)` üçlüsünü `p_cursor_*`
      parametreleriyle alıyor, `WHERE (hotness, created_at, id) < (cursor...)`
      ile doğrudan doğru satırdan devam ediyor — determinizm için `order by`'a
      üçüncü bir sütun (`id desc`) eklendi ve eski `routes_hotness_idx`
      üç-sütunlu bir indeksle (`hotness desc, created_at desc, id desc`)
      değiştirildi. Dart tarafında yeni bir `DiscoverRoutesCursor` value type
      (`RouteSummary`'ye eklenen `hotness` alanından `.fromLast` ile kurulur),
      `RoutesPort.discoverRoutes`'un `offset` parametresi `cursor`'a döndü.
      Keşif ekranına GERÇEKTEN kullanan bir "daha fazla yükle" düğmesi
      eklendi (`DiscoveryController.loadMore`, `DiscoveryState.hasMore`/
      `isLoadingMore`) — bir port yeteneği hiç çağrılmadan "kapatılmış"
      sayılmasın diye. Hem pgTAP'ta (sayfa1+sayfa2 tekrarsız/eksiksiz TAM 3
      satır) hem Dart adapter testinde (3 rota oluşturup 2 sayfada gerçek
      cursor'la çekme) canlı doğrulandı.
- [x] ~~Kişiselleştirme skoru uygulanmadı~~ (docs/01_MIMARI_VE_TEKNOLOJI.md §2.2:
      `final = 0.5×hotness + 0.3×proximity_score + 0.2×affinity_score`) —
      çözüldü, Faz 4 Sprint 4.2 (`0011_discover_personalization.sql`).
      Ağırlıklar spec'in kendi isteğiyle ("A/B test edilebilir") yeni bir
      `app_config` tablosuna (key/value, herkese açık salt-okunur) taşındı,
      hardcode EDİLMEDİ. `proximity_score` doğrusal (`1 - distance_m/
      radius_m`, ST_DWithin garantisi sayesinde ekstra clamp'a gerek
      yok), `affinity_score` ikili (çağıran rota sahibini takip ediyor mu
      — Sprint 4.1'in `follows` tablosu). `discover_routes`'un keyset
      cursor'ı `p_cursor_hotness`'tan `p_cursor_score`'a geçti (final_score
      SORGUYA ÖZGÜ, önceden hesaplanıp saklanamıyor — cursor'ın taşıdığı
      değer de buna göre değişti). pgTAP'ta "aynı hotness/mesafede takip
      edilen birinin final_score'u YÜKSEK, fark TAM OLARAK
      discover_score_weight_affinity ağırlığı kadar" gerçek regresyon
      testiyle doğrulandı.
- [x] ~~`hotness`'ın TAM formülü (`wilson_lower_bound(star_count, view_count) ×
      time_decay(age_hours)`) hâlâ uygulanmadı~~ — çözüldü
      (`0008_route_view_count.sql`). `routes.view_count` sütunu +
      `increment_route_view(route_id)` RPC'si (sadece YAYINLANMIŞ rotalarda
      sayar, dedup/rate-limit YOK — gerçek bir kötüye kullanım görülmeden
      eklenmedi) eklendi; `RouteDetailController._loadDetail` her başarılı
      detay yüklemesinde bunu fire-and-forget çağırıyor.
      `wilson_lower_bound(positive, total)` standart Reddit/HN formülüyle
      SQL fonksiyonu olarak yazıldı (`least()` ile star_count>view_count
      durumuna karşı korumalı — geriye dönük rotalarda view_count bu
      migration'dan önce hiç sayılmadığından mümkün). `recompute_route_hotness`
      artık `wilson_lower_bound(star_count, view_count) / (age_hours+2)^1.5`
      kullanıyor. pgTAP'ta hem sayaç davranışı hem de "aynı star_count,
      farklı view_count → farklı hotness" (Sprint 2.2'nin basitleştirilmiş
      formülünün YAKALAYAMAYACAĞI bir fark) gerçek regresyon testiyle
      doğrulandı; Dart adapter testinde `recordRouteView`'ın `view_count`'u
      gerçekten artırdığı canlı doğrulandı.
      **Kişiselleştirme skoru** (aynı maddenin bir alt parçası,
      `affinity_score`) HÂLÂ uygulanmadı — bu, sosyal grafiğe (takip
      edilenler, Faz 4) bağımlı, o olmadan yarım bir formül kurmak gerçek
      sinyal taşımaz; Faz 4'ten sonra ele alınmalı, bilerek bu oturumun
      kapsamı dışında bırakıldı.
- [x] ~~`discover_routes` RPC'sinin sabit 15km arama yarıçapı~~ — Sprint 2.4'te
      çözüldü, `RoutesPort.discoverRoutes`'a `radiusM` parametresi + keşif
      ekranında 5/15/30/50km çip satırı eklendi.

## Faz 3, Sprint 3.1 — paralel altyapı turu, bilerek kapsam dışı bırakılanlar

- [x] ~~GPX içe aktarmada dosya seçici `.gpx` uzantısına göre filtrelenmiyor~~ —
      çözüldü. `route_editor_screen.dart`'taki `_importGpx` artık `FileType.
      custom, allowedExtensions: ['gpx']` kullanıyor. ÖNCEKİ `FileType.any`
      kararının gerekçesi ("iOS'ta ek bir UTI bildirimi gerekebilir")
      `file_picker_darwin`'in kendi iOS kaynağı okunarak YANLIŞLANDI:
      `UTType(filenameExtension:)` çalışma anında dinamik çözülüyor, Info.plist
      bildirimi sadece uygulamanın BAŞKA uygulamalardan "Aç"ılabilir görünmesi
      için gerekli — kendi seçici çağrımızı filtrelemek için değil.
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
- [x] ~~`NavRerouting` (10s rota-dışı zaman aşımı) otomatik testlerde
      tetiklenmiyor~~ — çözüldü. `NavigationController`'a `@visibleForTesting`
      bir `clock` alanı eklendi (varsayılan `DateTime.now`, `start()`'ın
      `positionStream()` dinleyicisi artık `clock()` çağırıyor —
      `nav_reducer.dart`'ın saf `reduce()`'u HÂLÂ hiç `DateTime.now()`
      çağırmıyor, sadece bu controller'ın gerçek tick'lere zaman damgası
      ekleme sorumluluğu test edilebilir kılındı). Yeni bir
      `navigation_controller_test.dart` testi state'i ELLE `forceOffRoute`
      ile ayarlamadan, controller'ın KENDİ `positionStream()` akışından iki
      rota-dışı tick göndererek (aralarında saati 11 sn ilerleterek)
      `NavOffRoute -> NavRerouting` geçişinin organik olarak (reducer'ın
      `_advanceOffRoute` birikim mantığı üzerinden) gerçekleştiğini
      doğruluyor.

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
- [x] ~~`onRouteFraction` (varış özetindeki "rotanın %X'ini takip ettin")
      mesafe ağırlıklı değil, nokta-bazlı~~ — çözüldü. `track_matching.dart`
      artık her `TrackPoint` çiftinin arasındaki GERÇEK mesafeyi
      (`distanceMeters`) hesaplıyor; bir bacak SADECE İKİ UCU DA rotadaysa
      "rotada kat edilen mesafe"ye ekleniyor, sonuç bu toplamın izin GERÇEK
      toplam uzunluğuna oranı. Tek noktalı iz veya toplam mesafesi sıfır
      olan (kullanıcı tamamen durağan) izler için mesafe ağırlıklandırma
      anlamsız kaldığından nokta-bazlı orana düşülüyor. Yeni testler hem
      doğru oranı (elle hesaplanan bacak mesafeleriyle) hem de ESKİ
      nokta-bazlı hesaptan GERÇEKTEN farklı bir sonuç ürettiğini
      (uzun bir sapma bacağı artık tek nokta kadar hafife alınmıyor)
      doğruluyor.

## Faz 2, Sprint 2.3 — profil, bilerek kapsam dışı bırakılanlar
- [x] ~~Profil düzenleme ekranı yok~~ — Sprint 2.4'te çözüldü, `ProfilePort.
      updateProfile` + kendi profilinde düzenle ikonu/diyaloğu eklendi
      (`display_name`, RLS zaten `profiles_update_own` ile korumalıydı).
- [x] ~~Avatar yükleme yok~~ — çözüldü. Faz 4'e ertelenmişti ("Rota
      fotoğrafı/videosu + Supabase Storage" ile birlikte ele alınsın diye)
      ama Storage entegrasyonunun kendisi ufak/izole olduğundan burada
      ayrıca ele alındı — rota medyası hâlâ Faz 4'ün işi.
      `0009_avatar_storage.sql`: `avatars` public bucket'ı (5MiB limit,
      sadece jpeg/png/webp) + `storage.objects` RLS (herkes okur, sadece
      kendi `{user_id}/` klasörüne yazar/siler). `ProfilePort.uploadAvatar`
      sabit bir dosya adına (`avatar.{ext}`) `upsert: true` ile yazıp
      `profiles.avatar_url`'i cache-buster query param'lı public URL'e
      güncelliyor. `ProfileScreen`'de avatarın üzerine bir kamera rozeti
      eklendi (SADECE kendi profilinde) — `file_picker`'ın YERLEŞİK
      `FileType.image`'ı native görsel seçiciyi açıyor (yeni bir paket
      GEREKMEDİ). Rozetin GÖRSELİ küçük ama dokunma hedefi Material'ın
      48dp varsayılanında BIRAKILDI (Sprint 2.4'ün "custom
      minimumSize/constraints override'ı yok" ilkesini bozmamak için).
      Dart adapter testinde GERÇEK bir upload+profil güncelleme akışı
      canlı doğrulandı.
- [x] ~~Profildeki rota listesi sayfalanmıyor~~ — çözüldü.
      `RoutesPort.getUserRoutes` artık `limit`/`cursor` (`UserRoutesCursor`,
      `created_at`+`id`) alıyor. RPC gerekmedi (discover_routes'un aksine
      `ST_DWithin` gibi bir PostGIS filtresi yok) — PostgREST'in `.or()`'u
      ile `created_at < x OR (created_at = x AND id < y)` bileşik filtresi
      kuruldu, `.order('created_at', ...).order('id', ...)` ile determinizm
      sağlandı. Profil ekranına GERÇEKTEN kullanan bir "daha fazla yükle"
      düğmesi eklendi (`ProfileController.loadMoreRoutes`,
      `ProfileState.hasMoreRoutes`/`isLoadingMoreRoutes`) —
      `discoverRoutes`'un AYNI deseni. Dart adapter testinde (3 rota
      oluşturup 2 sayfada gerçek cursor'la çekme) canlı doğrulandı.

## Faz 4, Sprint 4.1 — takip/takipçi, bilerek kapsam dışı bırakılanlar

- [ ] **Birini engellemek, ondan önce var olan bir takip ilişkisini
      OTOMATİK kaldırmıyor** — `follows_insert_own` politikası YENİ bir
      takip isteğini engelliyor (bkz. `is_blocked_by` kontrolü,
      `0010_follows.sql`), ama A zaten B'yi takip EDERKEN B, A'yı
      engellerse mevcut `follows` satırı silinmez. `0006_block_
      enforcement.sql`'in kendi "sadece YENİ eylemler" kapsamıyla AYNI
      sınırlama — geriye dönük temizlik (ör. bir trigger'la engelleme
      anında karşılıklı follows satırlarını silmek) ayrı bir iş, gerçek
      bir şikayet/veri olmadan eklenmemeli.
- [x] ~~Takipçi/takip edilen LİSTESİ ekranı yok~~ — SONRADAN çözüldü
      (`b31a553`, bu maddenin YAZILMASINDAN sonraki bir commit) —
      `FollowListScreen` + `follows_select_all` RLS'i üzerinden gerçek
      liste, 2026-09-06'da `profile_follow_notifications_journey_test.
      dart` ile gerçek cihazda da uçtan uca doğrulandı. Bu madde
      SİLİNMEDİ, sadece kapatıldı işaretlendi — backlog'un stale kalmış
      bir girdisiydi, düzeltildi.

## Faz 4, Sprint 4.3 — rota medyası, bilerek kapsam dışı bırakılanlar

- [ ] **Bir rota SİLİNİRSE, `route_media` satırları CASCADE ile DB'den
      siliniyor ama Storage'daki GERÇEK dosyalar SİLİNMİYOR** —
      `0013_route_media.sql`'in kendi acceptance kriterinin ÖNGÖRDÜĞÜ TAM
      olarak bu (bkz. sprint promptunun "bir trigger/Edge Function
      gerekebilir, bu kabul kriterinin kendisi bunu ortaya çıkarsın"
      notu): saf SQL bir trigger'la `storage.objects`'ten satır silmek
      SADECE metadata'yı siler, GERÇEK S3/dosya sistemi nesnesini SİLMEZ
      (bu, Storage'ın kendi HTTP API'si üzerinden yapılmalı — self-hosted
      Postgres'ten pg_net gibi bir uzantıyla HTTP çağrısı yapmak mümkün
      ama bu sprint'in kapsamına alınmadı). PRATİKTE şu an ZARARSIZ:
      uygulamada HİÇBİR "rota sil" özelliği YOK (rotalar sadece
      oluşturuluyor/düzenleniyor/yayınlanıyor), bu yüzden bir rota satırı
      SADECE elle (ör. gelecekteki bir moderasyon/admin aracıyla)
      silinirse ortaya çıkar. Tek bir fotoğrafı silme (`deleteRouteMedia`)
      İSE Storage nesnesini DE GERÇEKTEN siliyor (adapter'da doğru sırada:
      önce Storage, sonra DB satırı) — sorun SADECE rota-seviyesi cascade
      senaryosunda. Rota silme özelliği eklenince BU İŞ de birlikte ele
      alınmalı.

## Faz 4, Sprint 4.4 — moderasyon, bilerek kapsam dışı bırakılanlar

- [ ] **Basit kötü-kelime taraması ML/AI değil** — `contains_banned_word()`
      (bkz. `0014_moderation.sql`) sentetik, üç kelimelik bir örnek liste
      kullanıyor (spec'in kendi kısıtı: "otomatik tarama minimal
      başlasın, gerçek ihtiyaç görülmeden büyütülmesin"). Gerçek bir
      profanity sözlüğü/ML sınıflandırıcısı ayrı, daha kapsamlı bir iş.
- [x] ~~Moderatör atama/kaldırma için bir admin aracı yok~~ — çözüldü
      (2026-09-06, `0023_moderator_admin_tool.sql`). Bir moderatör artık
      BAŞKA bir kullanıcının profilinden "Moderatör yap"/"Moderatörlükten
      çıkar" ile GERÇEKTEN atayabiliyor/geri alabiliyor —
      `ProfilePort.setModerator` + `ProfileScreen`'e viewer-moderatör
      koşullu buton eklendi. İLK moderatörün atanması HÂLÂ `service_role`
      gerektiriyor (kasıtlı — kimse kendi kendini ilk moderatör yapamaz).
      **[GERÇEK GÜVENLİK AÇIĞI, pgTAP'la YAKALANIP DÜZELTİLDİ]** İlk
      taslak, `role` sütununu `authenticated`'a GRANT edip SADECE yeni bir
      RLS politikasıyla kısıtlamayı denedi — ama `profiles_update_own`
      (`0002_profiles.sql`) AYNI komut için PERMISSIVE bir politika olarak
      ZATEN vardı ve kendi satırını her zaman güncellemeye izin veriyordu;
      politikalar OR'landığı için (AND değil) bu, sıradan bir kullanıcının
      KENDİNİ moderatöre yükseltebilmesine yol açıyordu.
      `moderator_admin_tool_test.sql` bunu GERÇEK bir testle yakaladı —
      düzeltme: `profiles_update_own`'ın `with check`'ine role'ün
      DEĞİŞMEMİŞ kalması şartı eklendi (rol değişikliği artık SADECE yeni
      `profiles_update_role_moderator` politikasından geçebiliyor).
      Gerçek cihazda da uçtan uca doğrulandı
      (`moderation_journey_test.dart`'a eklenen adım).
- [x] ~~[KRİTİK — güvenlik, ele alındı] `profiles.role` sütunu eklenince,
      `0002_profiles.sql`'in tablo-geneli `grant update` + `profiles_
      update_own` RLS'i BİRLEŞİNCE herhangi bir kullanıcı KENDİ rolünü
      'moderator'a yükseltebilirdi~~ — GERÇEK bir test yazılıp
      (`0002...`'in orijinal grant'ıyla) DOĞRULANDIKTAN sonra düzeltildi:
      tablo-geneli UPDATE grant'ı geri alınıp SADECE `display_name`/
      `avatar_url` sütunlarına yeniden verildi, `role` artık SADECE
      `service_role`'ün (RLS'i bypass eden) erişimine açık. Ayrıca
      `service_role`'ün BYPASS RLS özelliğinin TABLO SEVİYESİ grant'ları
      ATLAMADIĞI (bu projede daha önce hiçbir tabloda `service_role`'e
      açık grant verilmemişti) canlı test edilerek keşfedildi —
      `service_role`'e `profiles.role` için açık bir grant eklenmesi
      GEREKTİ.

## Faz 4, Sprint 4.5 — bildirimler (ADR-0009'un ortaya çıkardıkları)

> [2026-08-29] Sprint 4.5 KODLANDI: `push_tokens`/`notifications` tabloları
> + RLS + tetikleyiciler + webhook (pgTAP yeşil), `push` Edge Function
> (webhook zincirinin TAMAMI lokalde uçtan uca doğrulandı — SADECE gerçek
> FCM/OAuth2 çağrısı doğrulanamadı, bkz. aşağıdaki yeni madde),
> `NotificationPort`/`FirebaseNotificationAdapter` (Dart adapter testi
> yeşil), `NotificationsScreen` + push token otomatik kayıt/silme +
> dokunma-ile-yönlendirme (widget testleri yeşil). Aşağıdaki maddeler bu
> sprint YAZILIRKEN ortaya çıktı, kodla KAPATILAMAZLAR (hukuk/hesap/ücret
> işleri) — hâlâ açık.

- [ ] **[BETA BLOKLAYICI — hukuki] KVKK aydınlatma metni + açık rıza akışı yok.**
      ADR-0009 gereği cihaz push tokenı ve bildirim içeriği yurt dışına
      (Google/Apple) aktarılıyor. Bu, konum verisi işleyen bir uygulamada
      (bkz. `01_MIMARI_VE_TEKNOLOJI.md` — konum "GDPR'da özel nitelikli veri"
      sınıfına girebilir) ciddiye alınmalı. Yalnızca bildirimlerle de sınırlı
      değil: Supabase (veri barındırma) ve Sentry (hata izleme) de aynı
      kapsamda. **Beta öncesi bloklayıcı**, kod işi değil hukuk işi —
      ADR-0007/0008'deki "hukuki danışmanlık" kalemiyle birlikte ele alınmalı.
- [ ] **iOS push, $99'luk Apple Developer Program üyeliğine kilitli** —
      APNs `.p8` kimlik doğrulama anahtarı ücretsiz Apple hesabıyla
      ÜRETİLEMİYOR (doğrulandı). Sprint 4.5 bu yüzden **Android-önce**
      planlandı; iOS ayrı bir alt iş olarak üyelik alındığında açılır.
      Aynı üyelik zaten TestFlight/store yayını için de gerekli, yani
      bildirimlere özgü ekstra bir masraf değil — sadece sıralamayı
      belirliyor.
- [ ] **Uygulama ÖN PLANDAYKEN bildirim görsel olarak gösterilmiyor** — FCM
      ön plandaki uygulamada sistem bildirimi çizmez. Görsel bir bildirim
      isteniyorsa `flutter_local_notifications` gibi ek bir paket gerekir.
      Sprint 4.5'te ZORUNLU DEĞİL: ön planda uygulama-içi bir şerit/rozet
      yeterli. Gerçek bir kullanıcı talebi doğmadan paket eklenmemeli.
- [ ] **Uygulama-içi bildirim tercihleri yok** ("yeni yorum bildirimi
      istemiyorum" gibi). Sprint 4.5 OS seviyesindeki aç/kapa ile yetiniyor.
      Tetikleyici sayısı ikiden fazlaya çıkarsa (bkz. ADR-0009 uygulama
      kuralı 4) bu ayar gerçekten gerekli hale gelir.
- [ ] **[Sprint 4.5'in kabul kriteri HENÜZ karşılanmadı] Gerçek Firebase
      projesi/`google-services.json` yok** — Android için bile ücretsiz bir
      Firebase konsolu projesi oluşturulup `google-services.json`
      `apps/mobile/android/app/`'a eklenmeli, bir servis hesabı JSON'ı
      indirilip `supabase secrets set FCM_SERVICE_ACCOUNT_JSON=...` ile
      Edge Function'a, Vault'a da `push_edge_function_url`/
      `push_edge_function_secret` prod değerleriyle yazılmalı. Bu adım
      muhtemelen bir Google hesabı gerektirdiği için ELLE (Emre tarafından)
      yapılmalı — bkz. `infra/supabase/functions/push/index.ts`'in dosya
      başı "DOĞRULANMAMIŞ UYARI" notu: webhook zincirinin TAMAMI lokalde
      kanıtlı, SADECE gerçek FCM/OAuth2 çağrısı test edilemedi.
- [ ] **Push bildirim metni ŞU AN sabit Türkçe** (bkz.
      `infra/supabase/functions/push/index.ts`'in "v1 SINIRLAMASI" notu) —
      alıcının cihaz dili sunucu tarafında bilinmiyor, `push_tokens`'a bir
      `locale` sütunu EKLENMEDİ (kapsam dışı bırakıldı). İngilizce cihazlar
      da Türkçe push metni görür. Çok dilli hale getirmek `push_tokens`'a
      bir sütun + Edge Function'a bir metin tablosu eklemek demek.

## Faz 5, Sprint 5.3 — AI taslak rota, bilerek kapsam dışı bırakılanlar

- [ ] **`wayfare_ai` sistem hesabı (0018_ai_route_draft.sql) sosyal
      özelliklerde normal bir kullanıcı gibi görünür** — kullanıcı arama,
      takip listeleri, profil sayfası hiçbirinde ÖZEL OLARAK filtrelenmiyor.
      Gerçek bir kafa karışıklığı ("neden AI'ı takip edebiliyorum") ya da
      kötüye kullanım (birinin AI hesabını raporlaması/engellemesi gibi
      anlamsız bir etkileşim) görülmeden bir gizleme mekanizması
      eklenmedi — muhtemel çözüm: `profiles`'a bir `is_system` bool'u +
      keşif/arama sorgularının bunu hariç tutması.

## Faz 5, Sprint 5.4 — AI rota anlatısı, açık kalanlar

- [x] ~~Sağlayıcı Anthropic'ten Google Gemini'ye taşındı, `GEMINI_API_KEY`
      yok~~ — çözüldü (2026-09-05, bkz. ADR-0012). `GEMINI_API_KEY`
      eklendi, `ai-route-narrate` remote'a deploy edildi, gerçek bir
      Gemini çağrısı canlı doğrulandı (sentetik bir prob fonksiyonuyla —
      kalıcı test verisi bırakmadan): anlamlı, Türkçe, §7.6 sınırına uyan
      bir başlık/açıklama üretti.
- [x] ~~Gerçek pilot rota üretimi remote'ta yapılamıyor (Valhalla yerel)~~
      — remote'ta hâlâ mümkün DEĞİL (Valhalla `host.docker.internal:8002`
      üzerinden sadece yerelden erişilebilir), AMA 2026-09-05'te YEREL
      ortamda uçtan uca çalıştırılıp doğrulandı: `poi-ingest` (349 gerçek
      POI, Ankara/Çankaya) → `ai-route-draft` (7 gerçek taslak) →
      `ai-route-narrate` (7/7 "narrated", GÖZLE doğrulanmış anlamlı Türkçe
      metin) → `route-embed` (7/7 "embedded", komşuluk kalitesi kosinüs
      mesafesiyle doğrulandı — bkz. ADR-0012/0013 > Doğrulama). Valhalla'nın
      herkese açık bir adrese taşınması hâlâ backlog'da, ama Sprint 5.4/5.5
      artık TAMAMEN doğrulanmış durumda.
- [x] ~~AI taslaklarını incelemek için bir moderatör ekranı (mobil/admin)
      YOK~~ — çözüldü. `0021_ai_draft_moderation.sql`: moderatörlere ÖZEL
      SELECT/UPDATE RLS politikaları (AI taslaklarının sahibi `wayfare_ai`
      sistem hesabı olduğu için `routes_select_published_or_own`'un HİÇ
      kapsamadığı bir görünürlük boşluğu — moderatörler bile taslakları
      GÖREMİYORDU, ŞİMDİ görebiliyor). `apps/mobile/lib/features/ai_drafts/`
      (`ModerationScreen`'in AYNI deseni) + `RoutesPort.listAiDrafts`/
      `moderateAiDraft` + `SupabaseRoutesAdapter` implementasyonu +
      profil ekranına giriş ikonu. GERÇEK bir hata Dart adapter testiyle
      (`supabase_routes_adapter_ai_drafts_test.dart`) canlı yakalandı:
      moderatör bir taslağı REDDEDİNCE (`status='removed'`), PostgREST'in
      `UPDATE...RETURNING`'i güncellenmiş satırı KENDİ SELECT politikasına
      karşı tekrar kontrol ediyor — `status='draft'` şartı artık
      uymadığından BOŞ sonuç dönüyor, kod bunu yanlışlıkla "yetkisiz
      reddedildi" sanıyordu; politika `status in ('draft','removed')`e
      genişletilerek düzeltildi. pgTAP (`ai_draft_moderation_test.sql`,
      6 test) + Dart adapter testi (5 test) + widget testi (2 test)
      hepsi yeşil.

## Faz 5, Sprint 5.5 — içerik önerisi, bilerek yapılmayanlar

- [x] ~~Sağlayıcı Voyage AI'dan Google Gemini'ye taşındı, `VOYAGE_API_KEY`
      yok~~ — çözüldü (2026-09-05, bkz. ADR-0013). `route-embed` artık
      PAYLAŞILAN `GEMINI_API_KEY`'i kullanıyor, remote'a deploy edildi,
      gerçek bir Gemini embedding çağrısı canlı doğrulandı (768 boyutlu
      gerçek vektör döndü). `routes.embedding` boyutu 1024'ten 768'e düştü
      (`0022_route_embeddings_gemini.sql`).
- [x] ~~Sprint 5.5'in "komşuluk kalitesi" doğrulanmadı~~ — çözüldü, bkz.
      yukarıdaki madde.
- [ ] **[BİLEREK UYGULANMADI — ürün/hukuk kararı gerektiriyor] Konum bazlı
      akıllı bildirim (§7.6, Sprint 5.5'in planı) hiç yazılmadı.** Bunun
      için kullanıcı konumunun KALICI olarak saklanması gerekirdi — bu
      depoda böyle bir tablo/sütun hiç yok, eklemek projenin en dikkatli
      davrandığı alana (konum mahremiyeti — rota budama, 30 günlük iz
      silme, KVKK) yeni bir kalıcı kayıt eklemek demek. ADR-0009'un KVKK
      aydınlatma metni maddesiyle AYNI sınıf bir durma noktası — Emre'nin
      (gerekirse hukuki danışmanlığın) onayı olmadan koda geçilmedi.
      Alternatif/daha ucuz bir ilk sürüm: konumu HİÇ saklamadan, sadece
      kullanıcı uygulamayı açıkken CANLI konumuna göre "yakınında yeni bir
      AI rotası var" bildirimi (push DEĞİL, uygulama-içi bir şerit) —
      bu bile ayrı bir ürün kararı gerektirir, backlog'da bırakıldı.

## 2026-09-05 — A'dan Z'ye entegrasyon testi (integration_test) eklendi

Gerçek bir simulator/cihazda (iPhone 17, iOS Simulator), GERÇEK yerel
Supabase + GERÇEK yerel Valhalla'ya karşı — mock/fake YOK (sadece OS'un
konum izni diyaloğu, bkz. `_AlwaysGrantedLocationPort`'un doc'u). Bkz.
`apps/mobile/integration_test/`. Bu, projenin İLK gerçek cihaz testi —
şimdiye kadarki her şey `flutter test` (widget testleri, fake port'larla)
veya pgTAP'tı (backend, HTTP zinciri olmadan). Üç yolculuk:

1. `auth_and_home_journey_test.dart` — kayıt ol → konum izni → harita
   ekranı ana giriş noktaları; yanlış şifreyle giriş reddi.
2. `route_creation_publish_journey_test.dart` — rota çiz (gerçek Valhalla
   geometrisiyle) → gerçek Supabase'e senkron → profilde "Taslak" → GERÇEK
   bir "Yayınla" eylemiyle `status: published`.
3. `discovery_social_journey_test.dart` — İKİ ayrı gerçek kullanıcı: A
   yayınlar, B (TAMAMEN farklı hesap) `discover_routes` RPC'siyle GERÇEKTEN
   bulur, yıldızlar, yorum yapar — hepsi Supabase'e karşı doğrudan
   doğrulanmış.
4. `moderation_journey_test.dart` — A yayınlar, B rapor eder
   (`reports`'a GERÇEK INSERT), B GERÇEKTEN moderatöre yükseltilir
   (`promoteToModerator` — SADECE `service_role` ile mümkün, bkz. doc'u),
   B kendi moderasyon kuyruğunu açıp raporu "işlem alındı" işaretler.
5. `ai_drafts_journey_test.dart` — `seedAiDraftRoute` ile GERÇEK bir AI
   taslağı üretilir (`poi-ingest`+`ai-route-draft`'ı DOĞRUDAN
   `functions.invoke` ile çağırarak, gerçek yerel Valhalla'ya karşı), bir
   moderatör AI taslakları ekranından GERÇEKTEN yayınlar.

**Bilinen kısıt — TEK TEK çalıştır, dizin olarak DEĞİL:**
`flutter test integration_test/` (tüm dosyaları TEK çağrıda) dosyalar
arası veri/durum sızıntısına yol açabiliyor (canlı doğrulandı:
`moderation_journey_test.dart` tek başına HER ZAMAN yeşil, ama
`discovery_social_journey_test.dart`'tan HEMEN sonra dizin olarak
çalıştırılınca başarısız oldu). Her dosyayı AYRI AYRI çalıştır:
`flutter test integration_test/<dosya>.dart -d <device>`.

**Bu süreçte üç GERÇEK bulgu ortaya çıktı:**

1. **[DÜZELTİLDİ] iOS hiç build OLAMIYORDU.** `IPHONEOS_DEPLOYMENT_TARGET`
   13.0'da kilitliydi ama Firebase/file_picker artık 15.0 istiyor — CI'daki
   iOS build job'ı (`.github/workflows/ci.yml`) HÂLÂ `if: false` (Faz 0
   taslağı, hiç aktif edilmedi), bu yüzden bu regresyon AYLARDIR hiç
   yakalanmamıştı. 15.0'a yükseltilip düzeltildi (`ios/Runner.xcodeproj/
   project.pbxproj`, 3 hedef).
2. **[DÜZELTİLDİ] Mobilde kendi rotanı yayınlama eylemi HİÇ YOKTU.**
   `docs/01_MIMARI_VE_TEKNOLOJI.md`'nin "Yayınlamak açık bir eylem olmalı"
   kuralına rağmen, tek "Yayınla" düğmesi moderatörün AI taslağı onayıydı
   — normal kullanıcı rotaları senkronize oluyor ama SONSUZA KADAR `draft`
   kalıyordu, discovery/sosyal özellikler GERÇEKTE hiç test edilememişti.
   Backend (RLS `routes_update_own`, sütun GRANT'i) zaten hazırdı — SADECE
   istemci eksikti. `RoutesPort.publishRoute` + `RouteDetailController.
   publish` + `RouteDetailScreen`'e "Yayınla" butonu eklendi (rota sahibi +
   hâlâ draft'ken görünür). `RouteDetail`'e `status` alanı eklendi (önceden
   taşımıyordu). pgTAP GEREKMEDİ — mevcut RLS zaten yeterliydi.
3. **[AÇIK — takip gerekiyor] GERÇEK cihazda, profil ekranına geçişte bir
   `RenderFlex` taşması (75px)** — widget testlerinin SABİT test
   viewport'unda HİÇ görünmüyor, sadece gerçek bir iPhone ekran genişliğinde
   ortaya çıkıyor. Hangi widget olduğu bu oturumda KESİN olarak izole
   edilemedi ilk oturumda — **2026-09-06'da BULUNDU ve DÜZELTİLDİ**, bkz.
   aşağıdaki "2026-09-06" bölümü (gerçek kaynak: rota editörü, profil
   ekranı DEĞİL — ilk hipotez yanlış çıktı).

**Bilinen sınırlar / sonraki artış için:**

- `integration_test/` CI'ya BAĞLANMADI (gerçek bir iOS simulator/Android
  emulator gerektiriyor, GitHub Actions'ın `ubuntu-latest` runner'ında yok
  — macOS runner'ı zaten `if: false`, bkz. yukarıdaki madde 1). Şimdilik
  SADECE yerel, elle çalıştırılan bir doğrulama katmanı.
- Bu testler GERÇEK veri yazıyor — çalıştırdıktan sonra pgTAP'ı tekrar
  çalıştırmadan önce `supabase db reset` ŞART (canlı doğrulandı: sıfırlama
  olmadan `poi_ingest_test.sql`/`poi_clustering_test.sql`/
  `discover_routes_test.sql` gerçek POI/rota kalıntılarıyla başarısız
  oluyor).
- Kapsanmayan yolculuk — push bildirim TESLİMİ (uygulama-içi
  `notifications` satırı kapsandı — bkz. aşağıdaki "takipçi listesi"
  eklentisi de dahil — FCM teslimatı DEĞİL, gerçek bir cihaza push
  ulaşması bu katmanla test edilemez).

Takipçi listesi ekranı SONRADAN eklendi (AYNI gün):
`profile_follow_notifications_journey_test.dart`'a B'nin kendisini A'nın
takipçi listesinde GERÇEKTEN gördüğü bir adım eklendi (backlog: "Faz 4,
Sprint 4.1 — takipçi/takip edilen LİSTESİ ekranı yok" artık kapsanıyor).

## 2026-09-06 — `profile_follow_notifications_journey_test.dart` + 2 GERÇEK bug daha

6. yolculuk: A görünen adını değiştirir + rota yayınlar → B keşfeder,
A'nın profiline gidip GERÇEKTEN takip eder (`follows` INSERT) → bu GERÇEK
bir `new_follower` bildirimi üretir → A kendi hesabına GERİ dönüp (gerçek
bir sign-in) bildirim kutusunda görür. Bu süreçte İKİ GERÇEK bug daha
bulunup DÜZELTİLDİ:

1. **[DÜZELTİLDİ] Rota editöründe gerçek cihazda RenderFlex taşması
   (75px)** — `route_editor_screen.dart`'taki üç ulaşım modu `ChoiceChip`'i
   + geri al/ileri al ikonları içeren `Row`, gerçek telefon genişliğinde
   SIĞMIYORDU (widget testlerinin SABİT test viewport'unda hiç
   görünmüyordu). Bu, 2026-09-05'te "profil ekranı geçişinde" sanılan ama
   izole edilemeyen taşmanın GERÇEK kaynağıydı — o ilk hipotez YANLIŞTI,
   asıl neden rota editörünün HER açılışında vardı. `Expanded` +
   `SingleChildScrollView` (yatay) ile düzeltildi — taşan içerik artık
   overflow yerine kaydırılıyor.
2. **[DÜZELTİLDİ] Profil ekranı, ekrandan ayrılıp GERİ dönünce ESKİ
   veriyi gösteriyordu.** `profileControllerProvider` (`NotifierProvider.
   family`, `autoDispose` DEĞİL) bir kere yüklenince hafızada kalıcı
   kalıyordu — bir kullanıcı profilini görüntüleyip (ör. adını düzenleyip)
   BAŞKA bir ekrana geçip yeni bir rota oluşturduktan SONRA profiline
   GERİ dönünce, YENİ rota GÖRÜNMÜYORDU (uygulamayı yeniden başlatmadan).
   `.autoDispose` eklendi — ekrandan ayrılınca provider düşer, her GERÇEK
   geri dönüşte taze veri çeker. **[BENZER RİSK, DÜZELTİLMEDİ]**
   `discoveryControllerProvider`/`feedControllerProvider`/
   `moderationControllerProvider`/`aiDraftsControllerProvider` da AYNI
   kalıcı (autoDispose olmayan) desende — sadece `feed_screen.dart`'ın
   `RefreshIndicator`'ı var, diğerlerinde YOK. Bu ekranlarda da benzer bir
   "geri dönünce eski veri" riski TEORİK olarak var ama bu oturumda
   canlı doğrulanmadı/düzeltilmedi.

Ayrıca test altyapısında (`test_helpers.dart`) bir hata bulunup
düzeltildi: sign-in ekranında "Giriş yap" hem AppBar başlığında hem buton
etiketinde AYNI metin olduğu için `find.text(...).last` YANLIŞ widget'a
(statik başlığa) dokunup submit'i hiç TETİKLEMEDEN "başarılı" görünen bir
test üretiyordu — `find.widgetWithText(ElevatedButton, ...)` ile SADECE
gerçek butonu hedefleyecek şekilde düzeltildi, `yanlış şifre` testi de artık
GERÇEK bir hata mesajı arıyor (önceden sadece "hâlâ sign-in ekranındayız"
diyordu, ki bu tap hiç çalışmasa DA doğru çıkardı).
