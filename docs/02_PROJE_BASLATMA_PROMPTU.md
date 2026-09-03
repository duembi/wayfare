# Claude Code — Proje Başlatma ve Kod Üretme Rehberi

> Bu dosya, terminalden `claude` çalıştırdığında kullanacağın promptları içerir.
> Sırayla ilerle. Her bölüm bir öncekinin çıktısına dayanır.

---

## Bölüm 0 — Kurulum (bir kez)

```bash
# 1. Repo oluştur
mkdir <repo-adı> && cd <repo-adı> && git init

# 2. Bu paketteki dosyaları kopyala
cp /bu/klasör/CLAUDE.md .
cp -r /bu/klasör/.claude .
mkdir -p docs && cp -r /bu/klasör/docs/* docs/

# 3. Referans dokümanları da repoya koy (Claude bunları okuyabilsin)
cp /bu/klasör/00_YONETICI_OZETI.md      docs/
cp /bu/klasör/01_MIMARI_VE_TEKNOLOJI.md docs/

git add -A && git commit -m "chore: bootstrap project constitution and agent definitions"

# 4. Claude Code'u başlat
claude
```

**Doğrulama:** Claude Code açıldığında `/agents` yaz — 6 ajanı görmelisin.
`/help` ile slash komutlarını (`/feature`, `/adr`, `/ship`, `/migration`) kontrol et.

> ⚠️ `.claude` gizli bir klasördür. Windows Gezgini'nde göremiyorsan
> *Görünüm → Göster → Gizli öğeler*'i aç. `cp -r` yine de kopyalar.

---

## Bölüm 1 — ANA BAŞLATMA PROMPTU

> Bunu Claude Code'a **ilk mesaj** olarak yapıştır. Tek seferlik.

````
Sen bu projenin Tech Lead'i ve baş mühendisisin. Ben bilgisayar mühendisiyim;
algoritma, veri yapıları ve sistem tasarımı konularına hakimim, ancak mobil
ekosistemde ilk kez uçtan uca bir ürün geliştiriyorum. Bana kıdemli bir meslektaş
gibi davran: kararları gerekçelendir, trade-off'ları açıkla, hata yaptığımda söyle.

## Bağlam
Repo kökündeki CLAUDE.md dosyasını oku — bu projenin bağlayıcı anayasasıdır.
docs/00_YONETICI_OZETI.md ve docs/01_MIMARI_VE_TEKNOLOJI.md dosyalarını da oku;
tüm mimari kararların gerekçeleri orada. docs/adr/ klasörünü de tara.

Proje: rota tabanlı sosyal keşif uygulaması (kod adı Wayfare).
Faz: 0 (Temel kurulum). v1 kapsamı: sadece iOS + Android.
Ben: solo geliştirici, haftada ~20 saat, PoC/portfolyo öncelikli.

## Bu oturumdaki görevin: Faz 0'ı tamamla

### Ç1 — Monorepo iskeleti
- melos.yaml (workspace: apps/*, packages/*)
- .fvmrc → Flutter 3.44.7 pin
- Klasör yapısı CLAUDE.md §4'teki şemaya birebir uysun
- apps/mobile: `flutter create` ile
  ⚠️ BUNDLE ID ÜRÜN ADINDAN BAĞIMSIZ OLSUN. Ürün adı henüz kesin değil ve
  bundle ID / applicationId ilk store yayınından sonra ASLA değişmez
  (değiştirmek = yeni uygulama listesi = tüm yorum, indirme, sıralama sıfır).
  Nötr bir reverse-DNS kullan: com.<soyadım>dev.routes gibi. Kullanıcı görmez.
  Görünen ad (CFBundleDisplayName / android:label) ARB'den gelsin ki tek
  satırla değiştirilebilsin.
- packages/core: saf Dart paketi (flutter bağımlılığı YOK)
- packages/design_system, packages/adapters

### Ç2 — Kalite kapıları
- Kök analysis_options.yaml: very_good_analysis tabanı
  + avoid_dynamic_calls: error
  + prefer_const_constructors: error
  + always_declare_return_types: error
- packages/core için AYRI analysis_options.yaml: `flutter` import'unu
  yasaklayan bir kural (custom_lint ile veya en azından CI'da grep kontrolü)
- lefthook.yml: pre-commit → format + analyze + gitleaks
- melos script'leri: bootstrap, gen, analyze, test, test:coverage, format, format:check

### Ç3 — CI
.github/workflows/ci.yml:
- PR ve main push'ta tetiklen
- subosito/flutter-action@v2, flutter-version: 3.44.7, cache: true
- melos bootstrap → format:check → analyze (--fatal-infos) → test
- Android build job (sadece main'de, maliyet için)
- iOS build job'ını YAZ ama `if: false` ile devre dışı bırak (macOS runner pahalı,
  Faz 1'de açacağız) — nedenini yorum satırında açıkla

### Ç4 — Lokal altyapı
infra/docker-compose.yml:
- postgis/postgis:16-3.4 (init script'leriyle: postgis, pgcrypto, vector, pg_trgm, pg_cron)
- ghcr.io/gis-ops/docker-valhalla/valhalla (Türkiye extract'i, volume'lu)
- services/api (FastAPI, healthcheck endpoint'i olan minimal iskelet)
Makefile veya justfile ile kısayollar: `make up`, `make down`, `make db-shell`

### Ç5 — Design system iskeleti
packages/design_system:
- Design token'lar (renk, spacing 4pt grid, radius, elevation, typography scale)
- Koyu + açık tema
- İlk widget'lar: WfButton (primary/secondary/text), WfCard, WfChip, WfBottomSheet
- HEPSİ Material widget'larını SARMALASIN, doğrudan Material export etme
  (Flutter 3.44'te Material core'dan ayrılıyor — tek noktadan migration için)
- Marka-nötr token'lar kullan; ürün adı/logo henüz kesin değil
- Her widget için golden test

### Ç6 — i18n (şimdi, sonra değil)
- flutter_localizations + intl
- l10n.yaml, lib/l10n/app_tr.arb, app_en.arb
- Varsayılan tr, fallback en
- `appName` anahtarını ARB'ye koy — görünen ad buradan okunacak, hardcode edilmeyecek
- CI'da hardcoded string kontrolü için bir lint kuralı öner

### Ç7 — Observability
- sentry_flutter kurulumu
- Sentry DSN'i --dart-define ile (koda gömme)
- Release build'de --split-debug-info sembollerinin Sentry'ye yüklenmesi için
  CI adımı (şimdilik yorum satırında, Faz 1'de aktif edeceğiz)

### Ç8 — Supabase temeli
- supabase init
- infra/supabase/migrations/0001_extensions.sql
- 0002_profiles.sql: profiles tablosu + RLS (ENABLE + FORCE) + auth.users trigger'ı
- pgTAP kurulumu ve ilk RLS testi

### Ç9 — ADR'ler
docs/adr/ altında, /adr komutunun şablonunu kullanarak:
- ADR-0001: Flutter (Native ve React Native yerine)
- ADR-0002: Supabase + PostGIS (Firebase yerine)
- ADR-0003: Riverpod 3 (BLoC yerine)
- ADR-0004: MapLibre + Valhalla (Google Maps Platform yerine)
- ADR-0005: Drift (Isar/Hive yerine — bakım gerekçesi)
(ADR-0006 zaten var: ürün adı ertelendi. Numarayı tekrar kullanma.)
Her biri gerçek trade-off tablosu içersin, "X iyidir" demekle yetinme.
Her birine "yeniden değerlendirme tetikleyicisi" yaz.

### Ç10 — Backlog ve durum
- docs/backlog.md zaten var, gözden geçir
- docs/runbook.md zaten var, kendi ortamına göre güncelle
- CLAUDE.md §11'i güncelle

## Çalışma şekli

- Bu 10 çıktıyı SIRAYLA yap. Her birinden sonra dur, bana ne yaptığını özetle,
  devam etmemi bekle. Hepsini tek seferde yapma.
- Her adımda `melos run analyze` çalıştır ve temiz olduğunu göster.
- Bir şeyi bilmiyorsan (paket sürümü, API imzası) TAHMİN ETME — söyle, ben doğrulayayım.
  Özellikle CLAUDE.md §3'te "x" veya "en güncel stable" yazan sürümleri pub.dev'den
  doğrula ve kesin sürümü bana bildir.
- Bir karar trade-off içeriyorsa iki seçeneği de sun, birini öner, sebebini yaz.
- CLAUDE.md'deki bir kuralı ihlal etmen gerekiyorsa önce bana söyle.

Ç1 ile başla.
````

---

## Bölüm 2 — Faz 1 sprint promptları

Faz 0 bittikten sonra bunları sırayla kullan. Her sprint 3-5 günlük iş.

### Sprint 1.1 — Auth

```
/feature Kimlik doğrulama akışı

Detaylar:
- Supabase Auth: email/şifre + Google + Apple
- Apple Sign-In ZORUNLU (iOS'ta üçüncü taraf login sunuyorsan App Store kuralı)
- features/auth/ altında feature-first yapı
- domain: AuthUser entity, sealed AuthFailure
- application: AuthNotifier (@riverpod), signIn/signUp/signOut/refreshSession use case'leri
- data: SupabaseAuthRepository, AuthPort implementasyonu
- presentation: SignInScreen, SignUpScreen, splash/redirect mantığı
- go_router ile korumalı rota (redirect guard)
- Token'lar flutter_secure_storage'da; çıkışta TÜM lokal state temizlensin
- Hata mesajları ARB'de, kullanıcı dostu (ham Supabase hatası gösterme)

Kabul kriterleri:
- Kapat/aç → oturum korunuyor
- Token süresi dolunca sessizce yenileniyor
- Çıkış sonrası korumalı ekrana deep link ile gidilemiyor
- Ağ yokken anlamlı hata gösteriliyor
```

### Sprint 1.2 — Harita ekranı

```
/feature Harita ekranı ve kullanıcı konumu

- MapLibre (maplibre_gl), MapTiler dev stili
- MapPort arayüzü + MapLibreAdapter (packages/adapters) — SDK doğrudan
  presentation katmanından kullanılmasın
- Konum izni akışı: rationale ekranı → izin iste → reddedilirse ayarlara yönlendir
- Kullanıcı konumu göstergesi + "beni ortala" butonu
- Kamera durumu (merkez/zoom/bearing) uygulama açılışları arasında hatırlansın

KRİTİK KISIT:
Harita widget'ı konum provider'ını `watch` ETMEYECEK. Sadece `ref.listen` +
controller üzerinden imperatif güncelleme. RepaintBoundary ile sarılacak.
Bu kuralı ihlal eden kod üretirsen reddedeceğim.

Bitince perf-profiler ajanını çağır ve profil çıktısıyla doğrula.
```

### Sprint 1.3 — Rota çizim editörü (en kritik sprint)

```
/feature Rota çizim editörü

Bu uygulamanın kalbi. Buraya diğerlerinin iki katı özen göster.

Etkileşim:
- Haritaya dokun → waypoint ekle
- Waypoint'i sürükle → taşı
- Waypoint'e uzun bas → sil
- Ardışık waypoint'ler arası Valhalla ile yola oturtulmuş (snapped) segment
- Canlı önizleme: toplam mesafe, tahmini süre, yükseklik profili

Undo/redo — Command pattern:
- AddWaypointCommand, MoveWaypointCommand, DeleteWaypointCommand
- Sınırlı komut yığını (son 50)
- Her komut execute() ve undo() implement etsin

Teknik:
- Valhalla çağrıları debounce'lu (sürükleme sırasında her frame'de istek atma)
- RoutingPort arayüzü + ValhallaAdapter
- Kaydetmeden önce ST_Simplify (tolerans ~5m) — hem geom hem geom_preview üret
- Taslak lokal olarak Drift'te saklansın (uygulama kapanırsa kaybolmasın)
- Ağır polyline işlemleri compute() içinde

Önce /migration ile routes tablosunu oluştur (geo-backend ajanı, RLS dahil),
sonra istemciyi yaz.
```

### Sprint 1.4 — Offline-first senkronizasyon

```
/feature Offline-first veri katmanı

- Drift şeması: routes_cache, trace_points, outbox
- SQLCipher ile şifreli; anahtar flutter_secure_storage'da
- PRAGMA journal_mode=WAL
- Outbox pattern: offline yazmalar kuyruğa girer, bağlantı gelince gönderilir
- Çakışma politikası: sunucu otoritedir (updated_at karşılaştırması);
  kullanıcının kendi taslağı istisnadır, o korunur
- Riverpod 3'ün offline persistence özelliğini okuma tarafında kullan
- Bağlantı durumu göstergesi (UI'da açık, gizli değil)

Kabul kriteri:
Uçak modunda rota oluştur → uygulamayı kapat → aç → taslak duruyor →
bağlantıyı aç → otomatik senkronize oluyor, çift kayıt YOK (idempotency key).
```

---

## Bölüm 2b — Faz 4 sprint promptları

> Not: Faz 2 (Keşif/sosyal sinyal) ve Faz 3 (Navigasyon) için buradaki gibi
> önceden yazılmış sprint promptları YOK — o iki faz, `01_MIMARI_VE_TEKNOLOJI.md`
> §Faz 2/§Faz 3'ün kısa madde listesinden doğrudan uygulama sırasında
> somutlaştırıldı (fiilen teslim edilen kapsam `CLAUDE.md` §11'in geçmişinde
> kayıtlı). Faz 4 için Emre'nin isteğiyle ayrı bir plan çıkarıldı (2026-08-28) —
> `01_MIMARI_VE_TEKNOLOJI.md` §Faz 4'ün 6 maddesinden (Takip/takipçi, Akış,
> Rota medyası, Moderasyon, Bildirimler, Demo), Faz 1'in sprint formatında.

### Sprint 4.1 — Takip/takipçi (sosyal graf temeli)

```
/feature Takip/takipçi

- `follows` tablosu (follower_id, followed_id, created_at) + unique
  (follower_id, followed_id) — çift takip kaydı fiziksel olarak imkansız
- Kendini takip edememe: check constraint (follower_id <> followed_id)
- RLS: herkes SELECT (takipçi/takip sayısı herkese açık bir profil alanı),
  sadece kendi follower_id'sini INSERT/DELETE edebilir
- SocialPort'a (ya da yeni bir SocialGraphPort'a) followUser/unfollowUser/
  isFollowing/getFollowerCount/getFollowingCount
- ProfileScreen: takip et/takipten çık butonu (SADECE başkasının profilinde,
  kendi profilinde gösterilmez) + takipçi/takip edilen sayısı

Kabul kriteri:
A, B'yi takip eder → B'nin takipçi sayısı 1 artar. A takipten çıkar →
sayaç geri düşer. Aynı ikili için art arda iki takip isteği tek satır
üretir (unique constraint gerçekten test edilir).
```

### Sprint 4.2 — Akış (feed) + kişiselleştirme skorunun tamamlanması

```
/feature Takip akışı

- `get_following_feed` RPC: çağıranın takip ettiği kullanıcıların son
  yayınladığı rotalar, `created_at DESC` + keyset sayfalama — Sprint
  4.1'in follows tablosuna JOIN, discoverRoutes/getUserRoutes'un keyset
  desenini (bkz. DiscoverRoutesCursor/UserRoutesCursor) TEKRAR KULLAN,
  yeni bir sayfalama şekli icat etme
- FeedScreen: yeni bir sekme/rota, RouteSummaryCard'ı (discovery'den) TEKRAR
  KULLAN
- docs/backlog.md'deki "Kişiselleştirme skoru uygulanmadı" maddesi TAM
  OLARAK BURADA çözülür — artık gerçek `affinity_score` girdisi var
  (çağıran rota sahibini takip ediyor mu): discover_routes'a
  `final = 0.5×hotness + 0.3×proximity_score + 0.2×affinity_score`
  (docs/01_MIMARI_VE_TEKNOLOJI.md §2.2) eklenir, ağırlıklar config'ten
  okunabilir olsun (A/B test edilebilir, spec'in kendi isteği)

Kabul kriteri:
Takip edilen birinin yeni yayınladığı rota feed'de görünür, takip
edilmeyenin görünmez. discover_routes sonucunda, aynı hotness/mesafede
takip edilen birinin rotası takip edilmeyenden yukarıda çıkar (gerçek
bir affinity farkı test edilir, sadece "hata vermiyor" değil).
```

### Sprint 4.3 — Rota fotoğrafı/videosu (Storage)

```
/feature Rota medyası

- `route_media` tablosu (route_id, storage_path, media_type, sort_order) +
  RLS (sadece rota sahibi ekler/siler, herkes okur) — Sprint 2.3'ün avatar
  Storage deseninin (bkz. `0009_avatar_storage.sql`) AYNISI, `avatars`
  yerine `route-media` bucket'ı; route silinince medya cascade silinsin
- Rota editörü/detay ekranına fotoğraf ekleme UI (file_picker,
  FileType.image — avatar yüklemedeki AYNI desen)
- Detay ekranında basit bir galeri (yatay kaydırma yeterli, karşılaştırma
  gerektiren bir carousel kütüphanesi EKLENMESİN)
- Image transformation (thumbnail) Supabase Pro plan gerektirebilir —
  doğrulanmadan varsayılmasın, dev'de orijinal boyutla başla

Kabul kriteri:
Bir rotaya 3 fotoğraf eklenir, detay ekranında galeri olarak görünür,
rota silinince route_media satırları da (cascade ile) siliniyor —
storage'daki dosyaların da silindiği ayrıca doğrulanır (cascade sadece
DB satırını siler, Storage nesnesini SİLMEZ — bir trigger/Edge Function
gerekebilir, bu kabul kriterinin kendisi bunu ortaya çıkarsın).
```

### Sprint 4.4 — İçerik moderasyon hattı

```
/feature Moderasyon kuyruğu

- Faz 2'nin DÜŞÜK bulgusu (`reports.target_id` hiçbir tabloya karşı
  doğrulanmıyor) BURADA çözülsün — CHECK constraint veya target_type'a
  göre şartlı bir foreign key deseni
- `reports`'a durum sütunu (pending/reviewed/actioned) + 24 saatlik SLA
  alanı (ör. `sla_deadline_at`, insert trigger'ıyla `created_at + 24h`)
- Basit otomatik tarama: yorum/başlık için bir kötü-kelime listesi/regex —
  YAPAY ZEKA/ML bir sınıflandırıcı DEĞİL (spec'in "otomatik tarama"sı
  minimal başlasın, gerçek ihtiyaç görülmeden büyütülmesin)
- Basit bir moderatör listesi ekranı — RLS ile SADECE moderatör rolüne
  açık (yeni bir `profiles.role` sütunu veya ayrı bir `moderators` tablosu
  gerekebilir, hangisi seçileceği bu sprintte netleşsin)

Kabul kriteri:
Uygunsuz bir yorum raporlanır → moderasyon kuyruğunda "pending" görünür.
SLA süresi dolan bir rapor "overdue" olarak işaretlenir (pg_cron ile,
mevcut `recompute_route_hotness`'ın saatlik job desenini TEKRAR KULLAN).
```

### Sprint 4.5 — Bildirimler (FCM/APNs)

```
/feature Push bildirimleri

ÖNCE BİR ADR GEREKİR: FCM (Firebase) mi, doğrudan APNs+FCM ikilisi mi,
yoksa üçüncü parti (OneSignal) mi — maliyet/karmaşıklık trade-off'u
docs/adr/'a yazılmadan koda geçilmesin (ADR-0009 adayı).

- Seçilen sağlayıcının Flutter SDK'sı, push token kaydı (yeni bir
  `push_tokens` tablosu — profiles'a sütun EKLEME, bir kullanıcının
  birden fazla cihazı olabilir)
- Tetikleyiciler BAŞLANGIÇTA sadece ikiyle sınırlı: yeni takipçi, yeni
  yorum — yıldızlama gibi yüksek frekanslı olaylar spam riski taşır,
  gerçek bir şikayet olmadan eklenmesin (backlog'a not düşülsün)
- Bildirime dokunma → ilgili ekrana (profil/rota detayı) deep link

Kabul kriteri:
B, A'yı takip edince A'nın cihazına gerçek bir push bildirimi gelir
(gerçek bir cihaz/emulator ile, mock değil). Bildirime dokunmak doğru
ekranı açar.
```

### 🎯 Faz 4 demo

Bir kullanıcı başka birini takip eder → o kişinin yeni yayınladığı rota
akışta görünür → rotaya fotoğraf eklenmiş, galeri olarak görünüyor →
biri yorum yapar → takip edilen kişiye push bildirimi gider → uygunsuz
bir yorum raporlanır ve moderasyon kuyruğuna (pending, SLA'lı) düşer.

---

## Bölüm 2c — Faz 5 sprint promptları

> [2026-09-04] Faz 4'ün planlama deseninin (Bölüm 2b) devamı —
> `01_MIMARI_VE_TEKNOLOJI.md` §7.6 ve §8'in Faz 5 madde listesinden
> (Overpass POI çıkarma, H3+DBSCAN kümeleme, TSP+Valhalla optimized_route,
> LLM anlatı, pgvector öneri, konum bazlı bildirim), Faz 1/4'ün sprint
> formatında çıkarıldı. Bu SADECE bir plan — hiçbir Sprint 5.x'e henüz
> BAŞLANMADI, uygulamaya geçmeden önce docs/backlog.md'deki
> route_editor_controller_test.dart flake düzeltmesinin gerçek CI'da
> doğrulanması bekleniyor.
>
> §7.6'nın kendi uyarısı önemli: **LLM'in işi SADECE metin yazmak
> (başlık/açıklama/ipucu), koordinat/geometri ÜRETMEK DEĞİL** — geometrinin
> TEK kaynağı Valhalla. Her sprint'te bu sınır bilerek korunuyor.
>
> [2026-09-04] Pilot bölge Emre tarafından belirlendi: **Ankara / Çankaya
> — Bahçelievler, Beşevler, Emek mahalleleri.** Nominatim'den doğrulanan
> gerçek idari sınırlar (Bahçelievler Mahallesi bbox 39.9247–39.9328 /
> 32.8227–32.8323, Emek Mahallesi bbox 39.9127–39.9326 / 32.8139–32.8288,
> Beşevler bu ikisinin arasında kalan bir mahalle-altı semt) birleştirilip
> padding eklenerek Sprint 5.1'in kullanacağı sabit pilot bbox'a çevrildi:
> **güney 39.905, batı 32.805, kuzey 39.940, doğu 32.840.**

### Sprint 5.1 — Overpass POI çıkarma hattı

```
/feature POI çıkarma hattı

- `pois` tablosu: source ('osm' vb.), osm_id, osm_type (node/way/relation —
  OSM ID'leri SADECE kendi tipi içinde benzersiz, ikisi birlikte gerekir),
  category, name, location (geography(Point)), tags (jsonb), created_at +
  unique(source, osm_type, osm_id) — script'in aynı bölgeyi ikinci kez
  çalıştırması yinelenen satır ÜRETMESİN
- Overpass QL sorgusu (tourism=museum, historic=*, amenity=cafe, natural=*
  — §7.6'nın kendi kategori listesi), pilot bbox yukarıdaki [2026-09-04]
  notundaki sabit değerler — mevcut push (infra/supabase/functions/push)
  Edge Function desenini TEKRAR KULLAN, yeni bir dil/runtime İCAT ETME
  (Deno/TS)
- Batch/offline tetiklenir (manuel invoke — pg_cron'a bağlamak bu
  sprintin kapsamı DEĞİL, pilot tek seferlik bir doldurma), mobil
  uygulama BU FONKSİYONU HİÇ ÇAĞIRMAZ

Kabul kriteri:
Seçilen pilot bölge için Overpass'tan gerçek POI'ler çekilip `pois`'e
yazılır; script ikinci kez aynı bölge için çalıştırıldığında satır
sayısı DEĞİŞMEZ (unique constraint gerçekten test edilir).
```

### Sprint 5.2 — Kümeleme + POI seçimi

```
/feature POI kümeleme

- Kümeleme SQL/PostGIS içinde: `ST_ClusterDBSCAN` (zaten etkin, Ç1'den
  beri kurulu PostGIS'in bir parçası — infra/supabase/migrations/
  0001_extensions.sql) — YENİ bir extension/runtime GEREKMEZ
- AÇIK SORU: §7.6 H3 hex-indeksleme de öneriyor ama h3-pg Supabase'in
  yönetilen extension listesinde YOK (doğrulanmadı) — `ST_ClusterDBSCAN`
  tek başına yürünebilir mesafede kümeleme için YETERLİ olabilir, H3 bir
  performans optimizasyonu katmanı, gerçek bir performans sorunu
  görülmeden EKLENMESİN (YAGNI)
- Küme içinden 5-9 POI seçimi: popülerlik (basit bir proxy — OSM tag
  zenginliği veya kategori ağırlığı) + çeşitlilik (aynı kategoriden art
  arda değil) + kategori uyumu — karmaşık bir skorlama modeli DEĞİL, ilk
  sürüm basit bir ağırlıklı sıralama

Kabul kriteri:
Pilot bölgedeki POI'ler, yürünebilir mesafede (§7.6'nın "kümeleme"
tanımı) gerçek kümelere ayrılır; bir kümeden 5-9 POI seçen fonksiyon,
seçilenlerin kategori dağılımının tek kategoriye yığılmadığı gerçek bir
regresyon testiyle doğrulanır.
```

### Sprint 5.3 — TSP sıralama + Valhalla geometri + taslak rota

```
/feature AI rota taslağı üretimi

- Seçilen POI'lerin ziyaret sırası: TSP yaklaşımı (küçük n — 5-9 nokta —
  için basit bir nearest-neighbor + 2-opt yeterli, tam TSP çözücü
  GEREKMEZ)
- Sıralanan POI'ler Valhalla'nın `/optimized_route` (yoksa sıradan
  `/route`, waypoint sırası zaten TSP'den geldiği için) ile GERÇEK yürüme
  geometrisine dönüştürülür — mevcut `ValhallaRoutingAdapter`/
  `RoutingPort` deseni sunucu tarafında AYNI Valhalla instance'ına karşı
  TEKRAR KULLANILIR, ayrı bir HTTP istemci kodu İCAT EDİLMEZ
- Üretilen rota `routes` tablosuna `source='ai'`, `status='draft'`
  olarak yazılır — Faz 4.4'ün moderasyon kuyruğu deseni (pending/
  reviewed/actioned) burada da geçerli: bir insan onayı (published'e
  geçiş) olmadan hiçbir AI rotası herkese görünmez
- Doğrulama (§7.6 madde 7): uzunluk makul mü, otoyoldan geçiyor mu
  (Valhalla costing zaten yaya/bisiklet modunu dayatıyor ama TEKRAR
  kontrol), kendini kesiyor mu (ST_IsSimple), mevcut rotalarla %70+
  örtüşüyor mu (ST_HausdorffDistance) — örtüşen taslaklar otomatik
  ELENIR, kuyruğa hiç girmez

Kabul kriteri:
Bir kümeden üretilen taslak rota gerçek bir Valhalla geometrisi taşır
(düz çizgi DEĞİL), `status='draft'` olarak kaydedilir, mevcut bir rotayla
%70+ örtüşen bir taslak otomatik reddedilir (gerçek bir örtüşme
senaryosuyla regresyon testi).
```

### Sprint 5.4 — LLM anlatı üretimi + insan onay akışı

```
/feature AI rota anlatısı

ÖNCE BİR ADR GEREKİR (ADR-0010 adayı): hangi LLM sağlayıcısı — maliyet/
kalite/talimat-uyumu trade-off'u (§7.6'nın maliyet notu: "200 rota ×
~2000 token ≈ birkaç dolar", toplu/offline çalıştırılıyor) koda
geçmeden docs/adr/'a yazılmadan BAŞLANMASIN.

- LLM'e SADECE metin ürettirilir: başlık, açıklama, POI'ler arası geçiş
  cümleleri, pratik ipuçları — §7.6'nın kendi sınırı, koordinat/geometri
  ASLA LLM'den istenmez (Sprint 5.3'te zaten Valhalla'dan geldi)
- Üretilen metin, Sprint 5.3'ün draft rotasına yazılır — Sprint 4.4'ün
  moderasyon kuyruğuna DÜŞMEZ (o insan tarafından üretilen içerik için),
  ayrı bir "AI taslakları" listesi/ekranı gerekir (moderatör ekranının
  bir varyasyonu — Sprint 4.4'ün moderatör-rolü RLS deseni TEKRAR
  KULLANILIR)
- İnsan onayı: moderatör taslağı inceler, published'e geçirir ya da
  reddeder (reddedilen taslak silinir ya da 'rejected' olarak işaretlenir
  — hangisi, bu sprintte netleşsin)

Kabul kriteri:
Bir draft rotaya gerçek bir LLM çağrısıyla başlık+açıklama üretilir,
moderatör ekranında "AI taslağı, onay bekliyor" olarak görünür, onaylanınca
`status='published'`'e geçip normal keşif akışında (discover_routes)
görünür hale gelir.
```

### Sprint 5.5 — pgvector öneri + konum bazlı akıllı bildirim

```
/feature İçerik bazlı öneri + konum bildirimi

- Rota açıklamalarının embedding'i: `vector` extension zaten etkin
  (0001_extensions.sql) — §7.6'nın önerdiği "içerik bazlı" aşama, YENİ
  bir extension GEREKMEZ, sadece `routes`'a bir `embedding vector(N)`
  sütunu + embed edip yazan bir Edge Function
- Basit bir "sana benzer rotalar" sorgusu (`<->` mesafe operatörü) —
  §7.6'nın kendi uyarısı: işbirlikçi filtreleme/hibrit model bu fazın işi
  DEĞİL (1000+ kullanıcı eşiği), İCAT EDİLMESİN
- Konum bazlı akıllı bildirim: kullanıcı yakınına yeni bir AI rotası
  yayınlanınca (ya da geofence'e girince) bildirim — Sprint 4.5'in push
  altyapısı (push_tokens, NotificationPort, Edge Function) TEKRAR
  KULLANILIR, yeni bir bildirim kanalı İCAT EDİLMEZ; docs/backlog.md'nin
  "Sponsorlu POI pin'leri + geofence tetikli bildirim" maddesiyle
  KARIŞTIRILMASIN (o Faz 6, ticari; bu Faz 5, ücretsiz keşif bildirimi)

Kabul kriteri:
Bir rotanın detay ekranında "benzer rotalar" gerçek embedding mesafesiyle
sıralanır (rastgele sırayla AYNI olmadığı test edilir). Pilot bölgeye
yakın bir kullanıcıya, o bölgeye yeni bir AI rotası published olunca
gerçek bir push bildirimi gider.
```

> [2026-09-04] Uygulamaya geçilirken İKİ sapma oldu:
> 1. Embedding sağlayıcısı ADR-0010'un (Anthropic) DEĞİL, AYRI bir ADR'ın
>    (ADR-0011, Voyage AI) konusu oldu — Anthropic'in kendi embedding
>    modeli YOK, kendisi Voyage AI'yi tavsiye ediyor (WebSearch ile
>    doğrulandı).
> 2. Mesafe operatörü `<->` (L2/Öklid) DEĞİL, `<=>` (kosinüs mesafesi)
>    kullanıldı — metin embedding'leri için standart tercih, vektör
>    büyüklüğünden (magnitude) etkilenmiyor, sadece yöne bakıyor
>    (`0020_route_embeddings.sql`).
> 3. **Konum bazlı akıllı bildirim UYGULANMADI, BİLEREK.** Bunun için
>    kullanıcının GERÇEK/YAKLAŞIK konumunun kalıcı olarak saklanması
>    gerekir — bu depoda böyle bir tablo/sütun HİÇ YOK (canlı grep ile
>    doğrulandı) ve eklemek, bu projenin şimdiye kadarki EN dikkatli
>    davrandığı konuya (konum mahremiyeti — rota geometrisi budanıyor, iz
>    noktaları 30 günde siliniyor, KVKK) doğrudan yeni bir kalıcı konum
>    kaydı eklemek demek. Bu, Emre'nin (ya da bir hukuki danışmanın)
>    onayı olmadan gece yarısı tek başına verilecek bir karar DEĞİL —
>    ADR-0009'un KVKK aydınlatma metni maddesiyle AYNI sınıf bir durma
>    noktası. docs/backlog.md'ye açık bir madde olarak eklendi.

### 🎯 Faz 5 demo

Boş bir şehir/bölge, Overpass'tan çekilen gerçek POI'lerden kümelenmiş,
Valhalla geometrisiyle çizilmiş, LLM anlatısıyla süslenmiş ve bir
moderatör tarafından onaylanmış AI rotalarıyla dolar; yakındaki bir
kullanıcıya bu yeni rotalar için push bildirimi gider, detay ekranında
"benzer rotalar" gerçek bir öneri sıralaması gösterir.

---

## Bölüm 3 — Günlük kullanım kalıpları

### Yeni özellik
```
/feature <açıklama>
```

### Sıkıştığında (hata ayıklama)
```
Şu hatayı alıyorum ve <şunları> denedim:

HATA:
<tam stack trace — kısaltma>

KOD:
<ilgili dosya:satır>

DENEDİKLERİM:
1. ...
2. ...

BEKLEDİĞİM: ...
OLAN: ...

Tahmin etme. Önce hipotez listesi çıkar, sonra her birini nasıl eleyeceğimizi söyle.
En olası olandan başla.
```

> **Neden bu format işe yarar:** "Şu çalışmıyor" dediğinde Claude tahmin eder.
> Stack trace + denenenler + beklenen davranış verdiğinde eleme yapar. Fark büyük.

### Mimari kararlar
```
/adr <konu>
```

### PR öncesi
```
/ship
```

### Kod incelemesi (solo'da code review yerine)
```
Şu dosyaları kıdemli bir mühendis gözüyle incele: <dosyalar>

Bak:
- CLAUDE.md kurallarının ihlali
- Yanlış katmana konmuş mantık
- Test edilmemiş kenar durumlar
- Performans tuzakları (özellikle rebuild)
- Güvenlik/mahremiyet etkisi

Övgü yazma. Sadece değiştirilmesi gerekenleri, önem sırasına göre listele.
```

### Faz geçişi
```
Faz <N> bitti. Şunları yap:
1. CLAUDE.md §11'i güncelle
2. Biriken teknik borcu docs/backlog.md'ye yaz
3. Bu fazda alınan kararlardan ADR gerektirenleri belirle
4. Faz <N+1> için sprint planı çıkar (her sprint 3-5 gün, kabul kriterli)
5. Faz <N>'de neyi yanlış yaptığımı ve <N+1>'de neyi farklı yapmam gerektiğini söyle
```

---

## Bölüm 4 — Cowork (masaüstü) ile nasıl çalışırsın

Terminal Claude Code kod yazar. Cowork farklı işler için daha iyi:

| İş | Nerede | Neden |
|---|---|---|
| Kod yazma, refactor, test | **Terminal** | Repo bağlamı, dosya araçları, git |
| Mimari tartışması, "şunu mu bunu mu" | **Cowork** | Uzun düşünme, araştırma, web arama |
| Rakip analizi, pazar araştırması | **Cowork** | Web araması |
| Sunum/rapor üretme (portfolyo için) | **Cowork** | pptx/docx/pdf skill'leri |
| Faz sonu değerlendirmesi | **Cowork** | Kod bağlamı olmadan tarafsız bakış |
| OSM/POI veri keşfi, tek seferlik script | **Cowork** | Sandbox'ta Python |
| İsim/marka taraması | **Cowork** | Web + store araması |

**Pratik döngü:**
1. Cowork'te tartış → karar ver
2. Kararı ADR olarak yazdır → repoya koy
3. Terminalde `/feature` ile uygula
4. Faz sonunda Cowork'te değerlendir

---

## Bölüm 5 — Prompt yazma prensipleri (kendi promptların için)

1. **Rol + bağlam + kısıt + görev + çıktı formatı** sırası
2. **Kabul kriterlerini önden yaz.** "Şunu yap" değil, "şu doğru olduğunda bitmiştir"
3. **Negatif kısıtları açıkça belirt.** "Harita widget'ı watch etmeyecek" gibi
   yasakları yazmazsan varsayılan davranışı alırsın
4. **Tek seferde tek şey iste.** 10 maddelik prompt yazacaksan "sırayla yap,
   her adımdan sonra dur" ekle
5. **"Bilmiyorsan söyle" demeyi alışkanlık yap.** Özellikle sürüm ve API imzası
   konularında halüsinasyon riski gerçektir
6. **Trade-off iste.** "En iyisi ne?" yerine "iki seçeneği karşılaştır, birini öner"
7. **Örnek ver.** İstediğin kod stilinin bir örneğini göstermek, on paragraf
   açıklamadan etkilidir

---

## Bölüm 6 — İlk hafta kontrol listesi

- [ ] Nötr bundle ID belirlendi (ürün adı içermeyen reverse-DNS)
- [ ] Görünen ad ARB'de, hardcode değil — sonradan serbestçe değişebilir
- [ ] (Canlıya çıkmadan önce) İsim/marka kararı + TÜRKPATENT/EUIPO taraması
      → "Trip Advisor", "Triping", "Pathway", "Goodway", "Seyyah" elendi;
        gerekçeler docs/adr/0006 içinde
- [ ] GitHub repo açıldı, branch protection aktif
- [ ] Bu paketteki dosyalar repoya kondu, ilk commit atıldı
- [ ] `fvm install 3.44.7` çalıştı
- [ ] Ana başlatma promptu verildi, Ç1-Ç10 tamamlandı
- [ ] `docker compose up` ile Postgres + Valhalla ayakta
- [ ] Supabase projesi açıldı, ilk migration push'landı
- [ ] Gerçek bir Android **ve** iOS cihazda `flutter run` çalıştı
      (simülatör yeterli değil — sensör ve GPS yok)
- [ ] Apple Developer Program üyeliği başlatıldı (onay 1-3 gün sürebilir)
- [ ] Sentry projesi açıldı
- [ ] ADR-0001..0005 yazıldı
- [ ] North Star metriği tanımlandı ve docs/'a yazıldı
