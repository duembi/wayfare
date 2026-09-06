# CLAUDE.md — Proje Anayasası

> Bu dosya Claude Code'un her oturumda otomatik okuduğu bağlam dosyasıdır.
> Repo kökünde durur. Buradaki kurallar **bağlayıcıdır**, öneri değildir.
> Değiştirmek istediğinde önce bir ADR yaz.

---

## 1. Proje kimliği

**Wayfare** (geçici kod adı), rota tabanlı bir sosyal keşif uygulamasıdır. Kullanıcılar
harita üzerinde yürüyüş/bisiklet/scooter rotaları oluşturur, paylaşır, birbirlerinin
rotalarını keşfeder, yıldızlar ve yorumlar.

**Ne DEĞİLDİR:** Bir navigasyon uygulaması değildir. Google Maps ile yarışmıyoruz.
Navigasyon "yeterince iyi" olmalı; **keşif ve içerik kalitesi mükemmel** olmalı.
Bir özellik hangi kovaya girdiğini bilerek önceliklendir.

> **İsim durumu:** Ürün adı henüz kesinleşmedi; `Wayfare` geçici kod adıdır
> (bkz. `docs/adr/0006-urun-adi-ertelendi.md`). Görünen ad (display name) ARB
> dosyalarından gelir, istenildiği zaman değişir.
> **Bundle ID / applicationId ürün adını İÇERMEZ** — ilk store yayınından sonra
> asla değiştirilemez. Nötr reverse-DNS kullan (`com.<soyad>dev.routes` gibi).
> Ürün adını koda hardcode etme; her yerde `AppLocalizations.of(context).appName`
> üzerinden oku.

**Mevcut faz:** Faz 0 (Temel kurulum)
**v1 kapsamı:** Sadece iOS + Android. Web, akıllı saat, araç navigasyonu ve sokak
görünümü **kapsam dışıdır** — bunlarla ilgili kod yazma, öneri getirme.

---

## 2. Mutlak kurallar (asla ihlal etme)

1. **Faz dışı özellik yazma.** Kullanıcı Faz 3 özelliği isterse ve şu an Faz 1'deysek,
   uyar ve `docs/backlog.md`'ye eklemeyi öner.
2. **`packages/core` içinde `flutter` import'u YASAK.** Saf Dart. Analyzer bunu zorlar.
3. **Para her zaman `int`, minör birimde (kuruş).** `double`/`num` ile para **asla**.
4. **Harita widget'ı konum/heading provider'ını `watch` etmez.** Sadece `ref.listen` +
   imperatif controller çağrısı. Bu kural ihlal edilirse PR reddedilir.
5. **Her yeni tabloda RLS.** `ENABLE` + `FORCE` + en az bir SELECT ve bir INSERT
   politikası. RLS'siz tablo migration'ı üretme.
6. **Sır (secret) hiçbir zaman kaynak koda girmez.** `--dart-define-from-file` veya
   sunucu tarafı env. `service_role` anahtarı istemcide **asla**.
7. **İstemciden gelen hiçbir hesaplanmış değere güvenme.** Mesafe, süre, bakiye,
   sayaçlar sunucuda hesaplanır.
8. **Yayınlanan rota geometrisinin ilk/son 150 m'si budanır** (`publish_geometry()`).
   Ev adresi mahremiyeti. İstisnası yok.
9. **`git push --force` `main`'e yasaktır.**
10. **Test olmadan domain mantığı merge edilmez.**

---

## 3. Teknoloji yığını — sürümler kilitli

```yaml
# Bu sürümler ADR ile kilitlenmiştir. Değiştirmeden önce ADR güncelle.
flutter:  3.44.7          # FVM ile pinli — .fvmrc
dart:     3.12.x
platform:
  ios:     min 13.0          # Flutter 3.44 tabanı. Bazı paketler 14/15 dayatabilir —
                             # en yüksek gereksinimi al, Podfile'da tek yerden yönet.
  android: minSdk 24, targetSdk 36, compileSdk 36
  # ⚠️ 31 Ağustos 2026: Google Play yeni app ve güncellemelerde API 36 (Android 16)
  #    zorunlu kılıyor. Mevcut app'ler için minimum API 35. Baştan 36 hedefle.

dependencies:              # pubspec.yaml'da CARET (^) KULLANMA, kesin sürüm yaz
  flutter_riverpod:        3.4.2      # state management (pub.dev'den doğrulandı, 07.2026)
  riverpod_annotation:     en güncel stable   # codegen
  drift:                   2.34.3     # lokal DB (Isar/Hive ASLA — bakımsız, pub.dev'den doğrulandı)
  sqlcipher_flutter_libs:  0.6.x      # şifreli SQLite
  supabase_flutter:        2.x        # auth + db + storage + realtime
  maplibre_gl:             0.x        # harita render
  geolocator:              en güncel stable   # konum (PoC — üretimde
                             # flutter_background_geolocation lisansı değerlendirilecek)
  sensors_plus:            6.x        # ivmeölçer/jiroskop/manyetometre
  flutter_secure_storage:  9.x        # Keychain / Keystore
  freezed / json_serializable         # model codegen
  go_router:               en güncel stable   # navigasyon
  dio:                     5.x        # HTTP (interceptor + retry için)
  sentry_flutter:          en güncel stable   # crash reporting
  flutter_screenutil:      5.9.3      # responsive ölçekleme (Faz 1'den itibaren).
                             # ⚠️ Son yayın 2 yıl önce (05.2024), sağlık kontrolünü
                             # sınırda geçiyor — bkz. ADR-0007. UI katmanına izole
                             # kullan (design_system sarmalayıcıları arkasında),
                             # sistem textScaleFactor'ı ASLA sabitleme (erişilebilirlik).

  # ÖDEME — üç ayrı kaygı, üç ayrı katman (bkz. ADR-0007, ADR-0008, Türkiye'de Stripe yok)
  purchases_flutter:       en güncel stable   # RevenueCat — StoreKit/Play Billing
                             # sarmalayıcı. SADECE kullanıcı→uygulama IAP/abonelik için.
                             # Marketplace/payout (rota çizene ödeme) İÇİN DEĞİL.
  # Marketplace payout (Faz 6): iyzico Pazaryeri REST API, resmi Flutter SDK yok —
  # PaymentPort arkasında dio ile doğrudan entegre edilecek.
  # B2B işletme paneli faturalandırma (Faz 6/7, WEB — mobil değil): Paddle (Merchant
  # of Record). Reklam veren işletmenin web panelden ödeme yaptığı akış. Paddle
  # Türkiye'yi satıcı ülke olarak destekliyor (Stripe desteklemiyor) — bkz. ADR-0008.
  # Mobil IAP'te veya marketplace payout'ta KULLANILMAZ (App Store red riski /
  # Paddle'ın kendi kısıtı — sebepler ADR-0008'de).

# ⚠️ "x" ve "en güncel stable" yazan yerlerde Claude Code kesin sürümü
#    pub.dev üzerinden DOĞRULAYIP pubspec'e yazmalı ve bana bildirmelidir.
#    Sürüm uydurma. Kesin sürüm yazıldıktan sonra bu dosyayı güncelle.

dev_dependencies:
  build_runner, custom_lint, riverpod_lint, very_good_analysis, mocktail, patrol

backend:
  supabase:   Postgres 16 + PostGIS 3.4 + pgcrypto + pgvector + pg_trgm + pg_cron
  api:        Python 3.12 + FastAPI + Pydantic v2 + asyncpg   (Docker)
  routing:    Valhalla (ghcr.io/gis-ops/docker-valhalla)      (Docker)
  tiles:      MapTiler (dev) → Protomaps .pmtiles (prod)

araçlar:
  fvm, melos, gitleaks, lefthook (git hooks), fastlane
```

**Yasaklı bağımlılıklar ve sebepleri:**

| Paket | Sebep |
|---|---|
| `isar`, `hive` | Orijinal geliştirici tarafından terk edildi, bakımsız |
| `get` (GetX) | Anti-pattern teşvik eder, derleme zamanı güvenliği yok |
| Google Maps SDK | 2026 SKU fiyatlaması + vendor lock-in (bkz. ADR-0004) |
| **Stripe** (marketplace/payout için) | Türkiye desteklenen ülke listesinde değil — bkz. ADR-0007 |
| AGPL/GPL lisanslı her şey | Kapalı kaynak store uygulaması |

---

## 4. Repo yapısı

```
<repo>/
├── CLAUDE.md                      ← bu dosya
├── melos.yaml
├── .fvmrc                         ← Flutter sürüm pin
├── apps/
│   └── mobile/                    ← Flutter uygulaması
│       └── lib/
│           ├── main.dart
│           ├── app/               ← router, tema, DI kökü
│           └── features/          ← FEATURE-FIRST, katman-first DEĞİL
│               ├── auth/
│               │   ├── domain/        entity, value object, port (arayüz)
│               │   ├── application/   use case, servis, state notifier
│               │   ├── data/          repository impl, DTO, mapper
│               │   └── presentation/  screen, widget, controller
│               ├── route_editor/
│               ├── discovery/
│               ├── navigation/
│               └── profile/
├── packages/
│   ├── core/                      ← SAF DART. flutter import YASAK
│   │   └── lib/
│   │       ├── domain/            ortak entity'ler, Result<T,F>, sealed hatalar
│   │       ├── ports/             RoutingPort, LocationPort, MapPort, PaymentPort
│   │       └── logic/             ranking, mesafe, costing eşlemesi, geo yardımcıları
│   ├── design_system/             ← Wf* widget'ları, token'lar, tema
│   └── adapters/                  ← port implementasyonları (Valhalla, MapLibre, ...)
├── services/
│   └── api/                       ← FastAPI, Dockerfile
├── infra/
│   ├── docker-compose.yml
│   ├── supabase/migrations/       ← sıralı .sql dosyaları
│   └── valhalla/
├── docs/
│   ├── adr/                       ← mimari karar kayıtları
│   ├── backlog.md                 ← faz dışı fikirler buraya
│   └── runbook.md
└── .github/workflows/
```

**Feature-first neden:** Bir özellik üzerinde çalışırken tek klasörde kalırsın.
Katman-first (`lib/models/`, `lib/screens/`, `lib/services/`) yapıda tek bir özellik
değişikliği 6 farklı klasöre dokunur. Solo geliştiricide bu navigasyon maliyeti gerçektir.

---

## 5. Mimari kurallar

### Bağımlılık yönü — tek yönlü, istisnasız

```
presentation ──► application ──► domain ◄── data
                                   ▲
                            (domain hiçbir şeyi bilmez)
```

`domain` katmanı Flutter, Supabase, HTTP, SQLite — hiçbirini bilmez.
İhlal edersen test edilemez hale gelir.

### Kullanılacak tasarım desenleri (ve nerede)

| Desen | Nerede | Neden |
|---|---|---|
| **Repository** | Her `data/` katmanında | Veri kaynağını soyutlar; offline-first ve test için şart |
| **Ports & Adapters** | `core/ports` + `adapters/` | Valhalla→GraphHopper geçişi tek dosya olsun |
| **Result / Either** | Tüm katman sınırları | Exception katmanlar arası uçmaz. `sealed class Result<T,F>` |
| **Strategy** | `TravelModeStrategy` | Her ulaşım modunun costing'i, ikonu, hız varsayımı farklı |
| **State (sealed FSM)** | `NavState` | Navigasyon gerçek bir sonlu durum makinesi; exhaustive `switch` derleyici garantisi verir |
| **Command** | Rota editörü undo/redo | `AddWaypointCommand`, `MoveWaypointCommand`... Kullanıcı harita üstünde hata yapacak |
| **Factory** | `RouteFactory` | Rota 3 kaynaktan gelir: kullanıcı çizimi, AI, GPX import |
| **Observer** | Riverpod provider'ları | Zaten framework veriyor |
| **Outbox** | Senkronizasyon | Offline yazmaların kaybolmaması |
| **Adapter** | Harita/rota/ödeme SDK sarmalayıcıları | Vendor değişimi |

### Anti-pattern'ler — bunları görürsen düzelt

- Widget `build()` içinde iş mantığı
- Tanrı provider (tüm uygulama state'i tek notifier'da)
- Singleton (`GetIt` yerine Riverpod DI kullan)
- Katmanlar arası exception fırlatma (`Result` kullan)
- `setState` ile paylaşılan state yönetimi
- `dynamic` tip (analyzer bunu hata sayar)
- Ham SQL string interpolasyonu (parametreli sorgu kullan)
- Erken mikroservisleştirme

---

## 6. Kod standartları

```yaml
# analysis_options.yaml — very_good_analysis tabanı + ek sertlikler
errors:
  avoid_dynamic_calls: error
  prefer_const_constructors: error
  always_declare_return_types: error
```

- **Sınıflar:** `final class` varsayılan. Genişletilecekse açıkça `base`/`sealed`/`abstract`.
- **Null safety:** `!` operatörü yasak sayılır. Kullanacaksan yanına neden yorumu yaz.
- **İsimlendirme:** Dart konvansiyonu. Değişken/yorum/commit **İngilizce**;
  kullanıcıya görünen metin **ARB dosyalarında** (`tr`, `en`).
- **Dosya boyutu:** >300 satır = böl.
- **Fonksiyon:** >40 satır veya >3 iç içe seviye = böl.
- **Yorum:** *Ne* yaptığını değil, *neden* yaptığını yaz.
- **`// TODO:` yasak.** Ya yap ya `docs/backlog.md`'ye yaz.

---

## 7. Git iş akışı

```
main ──●────●────●────●──►   her zaman yeşil, her zaman release'e hazır
        \    \
         ●    ●   feat/* — MAKS 72 SAAT
```

**Branch:** `feat/WF-12-route-drawing` · `fix/WF-31-ios-bg-location` · `chore/...` · `spike/...`

**Commit (Conventional Commits, İngilizce):**
```
feat(route-editor): add undo/redo via command stack
fix(nav): stop map rebuild on location tick
perf(discovery): return simplified geometry in list endpoint
docs(adr): add ADR-0007 valhalla vs graphhopper
```

**Ne zaman commit:** Her mantıksal birim bittiğinde. "Gün sonu" değil.
**Ne zaman push:** Her commit'ten sonra. Lokal repo yedek değildir.
**Ne zaman PR:** Branch 72 saati doldurmadan önce, mutlaka.
**Merge:** Squash. CI yeşil olmadan asla.

**Definition of Done — hepsi işaretlenmeden PR açma:**
- [ ] `melos run analyze` temiz (0 uyarı)
- [ ] `melos run test` geçiyor
- [ ] Yeni domain mantığının unit testi var
- [ ] Yeni tablo varsa RLS politikası + pgTAP testi var
- [ ] Kullanıcıya görünen metin ARB'de (hardcoded string yok)
- [ ] Gerçek cihazda (simülatör değil) manuel doğrulama yapıldı
- [ ] Sır sızıntısı yok (`gitleaks detect`)
- [ ] Geri döndürülemez karar varsa ADR yazıldı

---

## 8. Sık kullanılan komutlar

```bash
# Kurulum
fvm install && fvm use 3.44.7
dart pub global activate melos && melos bootstrap

# Geliştirme
melos run gen            # build_runner watch
fvm flutter run -d <device> --dart-define-from-file=config/dev.json
docker compose -f infra/docker-compose.yml up -d

# Kalite
melos run analyze
melos run test
melos run format
gitleaks detect --no-banner

# Performans — ASLA debug modda ölçme
fvm flutter run --profile --trace-startup
fvm flutter build apk --analyze-size

# Veritabanı
supabase migration new <ad>
supabase db push
supabase db lint

# Release
fvm flutter build appbundle --obfuscate --split-debug-info=build/symbols \
    --dart-define-from-file=config/prod.json
```

---

## 9. Claude Code için çalışma protokolü

### Her görevde bu sırayı izle

1. **Anla** — İstek hangi faza ait? Faz dışıysa uyar, yapma.
2. **Keşfet** — İlgili mevcut kodu oku. Varsayma. `docs/adr/` klasörünü kontrol et.
3. **Planla** — Değişecek dosyaları listele, onay al. 3 dosyadan fazlaysa mutlaka plan sun.
4. **Uygula** — Küçük, test edilebilir adımlar. Her adımda `analyze` çalıştır.
5. **Test et** — Domain mantığı için unit test yaz. Test yazmadan "bitti" deme.
6. **Doğrula** — `melos run analyze && melos run test`.
7. **Raporla** — Ne değişti, neden, hangi trade-off yapıldı, ne test edilmedi.

### Bunları yapma

- Sürüm yükseltme (ADR olmadan)
- Yeni bağımlılık ekleme (§3 sağlık kontrolünden geçirip onay almadan)
- Migration yazıp RLS eklememe
- "Şimdilik böyle kalsın" tarzı geçici çözüm (ya doğru yap ya backlog'a yaz)
- Kullanıcı sormadan mimariyi refactor etme
- Test dosyalarını "sonra yazarız" diye atlama

### Bunları her zaman yap

- Belirsizlik varsa **sor**, tahmin etme
- Bir karar trade-off içeriyorsa **iki seçeneği de sun**, birini öner, sebebini yaz
- Bir şeyi bilmiyorsan **bilmediğini söyle** (özellikle sürüm/API detayları)
- Güvenlik veya mahremiyet etkisi varsa **belirt**
- Bu dosyadaki bir kuralı ihlal etmek gerekiyorsa **önce söyle**

---

## 10. Alt ajanlar (subagents)

`.claude/agents/` altında tanımlı. Uygun olduğunda **sen kendin çağır**:

| Ajan | Ne zaman |
|---|---|
| `flutter-architect` | Yeni özellik iskeleti, state yapısı, widget ağacı tasarımı |
| `geo-backend` | PostGIS şema/sorgu, migration, RLS, Valhalla entegrasyonu |
| `security-auditor` | Her PR öncesi; auth/ödeme/PII/konum'a dokunan her değişiklikte |
| `perf-profiler` | Jank raporu, rebuild analizi, sorgu planı incelemesi |
| `ux-reviewer` | Yeni ekran; HIG/Material uyumu, erişilebilirlik denetimi |
| `test-engineer` | Test yazma, fake/mock kurulumu, GPX replay fixture'ları |

---

## 11. Mevcut durum

```
FAZ:          2, 3 ve 4 TAMAMEN KAPALI (cihaz-bağımsız kapsam) — Faz 4'ün
              5 sprinti (takip/takipçi, akış + kişiselleştirme skoru,
              rota medyası, moderasyon, bildirimler) bitti; Sprint 4.5'in
              kabul kriteri ("gerçek cihaza push") Emre'nin gerçek bir
              Firebase projesi kurmasını bekliyor, kod tarafı tamam.
              [2026-09-04] Faz 5'in (AI rota üretimi) 5 sprintlik planı
              (docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2c) TAMAMEN
              koda geçti — pilot bölge Ankara/Çankaya (Bahçelievler,
              Beşevler, Emek). Sprint 5.1-5.3 (POI çıkarma, kümeleme,
              TSP+Valhalla taslak rota) UÇTAN UCA canlı doğrulandı, gerçek
              kabul kriterlerini karşılıyor. Sprint 5.4 (AI anlatı) VE
              5.5'in (pgvector öneri) backend'i koda geçti (ADR-0010
              Anthropic, ADR-0011 Voyage AI) ama kabul kriterleri gerçek
              `ANTHROPIC_API_KEY`/`VOYAGE_API_KEY` bekliyor — Emre
              eklemeli, bkz. docs/backlog.md. Sprint 5.5'in "konum bazlı
              bildirim" kısmı BİLEREK uygulanmadı — ürün/hukuk kararı
              gerektiriyor (KVKK, kalıcı konum kaydı), bkz. docs/backlog.md.
              Sprint 5.4'ün mobil moderatör ekranı (AI taslakları
              inceleme) SONRADAN tamamlandı — bkz. aşağıdaki BİLİNEN
              BORÇ notu (0021_ai_draft_moderation.sql).
              Faz 5'in TÜMÜ bitince kalan tek iş Faz 6/7 (ertelendi) —
              proje bu noktada "planlanan v1 kapsamı" olarak TAMAMLANMIŞ
              sayılabilir (bkz. 00_YONETICI_OZETI.md'nin zaman çizelgesi).
              [2026-09-05] ADR-0010/0011'in "Emre'nin Anthropic/Voyage
              anahtarı YOKSA" yeniden değerlendirme tetikleyicisi
              GERÇEKLEŞTİ — Emre'nin elinde Anthropic/Voyage değil Google
              Gemini anahtarı olduğu ortaya çıktı. ADR-0012 (anlatı) ve
              ADR-0013 (embedding) yazıldı, ADR-0010/0011 "Geçersiz"
              işaretlendi. `ai-route-narrate`/`route-embed` artık ikisi de
              PAYLAŞILAN tek bir `GEMINI_API_KEY` bekliyor;
              `routes.embedding` boyutu 1024'ten 768'e düştü
              (`0022_route_embeddings_gemini.sql` — gerçek veri hiç
              yazılmamıştı, yeniden üretim gerekmedi). Emre'nin ilk kez
              bir Supabase projesi/veritabanı kurduğu oturum: proje
              oluşturuldu, `supabase login` + `supabase link` yapıldı, TÜM
              22 migration remote veritabanına push edildi (`supabase db
              push --linked`), `GEMINI_API_KEY` eklendi, iki fonksiyon
              deploy edildi. GERÇEK bir Gemini çağrısı (hem
              `generateContent` hem `batchEmbedContents`) geçici, kendi
              kendini temizleyen bir prob fonksiyonuyla CANLI doğrulandı —
              200 durum kodu, anlamlı Türkçe başlık/açıklama, 768 boyutlu
              gerçek vektör (prob fonksiyonu test sonrası SİLİNDİ, kalıcı
              veri bırakmadı). Gerçek pilot rota üretimi
              (`poi-ingest`→`ai-route-draft`) remote'ta hâlâ mümkün değil
              (`ai-route-draft` Emre'nin yerel Docker'daki Valhalla'sına
              bağımlı), AMA AYNI gün yerel ortamda TAM zincir uçtan uca
              çalıştırıldı: `poi-ingest` (Ankara/Çankaya bbox'ından 349
              gerçek POI) → `ai-route-draft` (7 gerçek taslak) →
              `ai-route-narrate` (7/7 "narrated", anlamlı Türkçe metin
              GÖZLE doğrulandı) → `route-embed` (7/7 "embedded", komşuluk
              kalitesi kosinüs mesafesiyle doğrulandı — iki kahve temalı
              rota birbirini EN YAKIN komşu buldu). Faz 5 Sprint 5.4/5.5
              artık TAMAMEN doğrulanmış durumda.
              [2026-09-05] Projenin İLK gerçek cihaz testi eklendi —
              `apps/mobile/integration_test/` (3 yolculuk: auth+harita,
              rota oluştur+yayınla, iki-kullanıcılı keşif+sosyal), gerçek
              simulator + gerçek yerel Supabase + gerçek yerel Valhalla'ya
              karşı, mock YOK (sadece OS konum izni override edildi —
              simulator TCC'si güvenilmez bulundu). Bu süreçte İKİ gerçek
              bug bulunup DÜZELTİLDİ: (1) iOS build'i 13.0→15.0 deployment
              target uyuşmazlığı yüzünden HİÇ ÇALIŞMIYORDU (CI'nın iOS
              job'ı hâlâ `if: false`, hiç yakalanmamıştı); (2) mobilde
              kendi rotasını yayınlama eylemi HİÇ YOKTU (backend hazırdı,
              sadece istemci eksikti) — `RoutesPort.publishRoute` +
              `RouteDetailScreen`'e "Yayınla" butonu eklendi. Bir ÜÇÜNCÜ
              bulgu (gerçek cihazda 75px'lik bir RenderFlex taşması)
              izole edilemedi, backlog'a not düşüldü.
              [2026-09-06] Kalan yolculuklar eklendi — moderasyon (rapor
              et → moderatör işleme alır), AI taslakları (gerçek
              poi-ingest+ai-route-draft ile üretilip moderatör yayınlar),
              profil düzenleme+takip+bildirim (A adını değiştirir, B
              takip eder, A gerçek bir bildirim görür). 2026-09-05'in
              izole edilemeyen RenderFlex bulgusu BULUNDU — gerçek kaynak
              profil DEĞİL, rota editörünün ulaşım modu seçim satırıydı,
              `Expanded`+yatay kaydırma ile düzeltildi. AYRICA yeni bir
              gerçek bug bulundu: `profileControllerProvider` autoDispose
              olmadığı için profil ekranı, başka bir ekrana geçip yeni
              rota oluşturduktan SONRA geri dönünce ESKİ veriyi
              gösteriyordu — `.autoDispose` eklendi. Aynı riskin
              discovery/feed/moderation/ai_drafts controller'larında da
              TEORİK olarak var olabileceği not düşüldü (düzeltilmedi).
              Detay: docs/backlog.md > "2026-09-06 —
              profile_follow_notifications_journey_test.dart".
              [2026-09-06, devam] Backlog taraması: "Takipçi/takip edilen
              LİSTESİ ekranı yok" maddesi STALE bulundu (özellik `b31a553`
              ile çoktan yapılmıştı) — kapalı işaretlendi. Sonra Emre'nin
              "kod ile ilgili her şeyi kendin hallet" yetkisiyle
              "Moderatör atama/kaldırma için bir admin aracı yok" maddesi
              KAPATILDI — `0023_moderator_admin_tool.sql` +
              `ProfilePort.setModerator` + `ProfileScreen`'e buton.
              **GERÇEK bir güvenlik açığı pgTAP'la yakalanıp
              düzeltildi**: ilk taslak `profiles_update_own`'ın (ZATEN var
              olan, kendi satırını her zaman güncelleyebilen) politikayla
              OR'landığını hesaba katmamıştı — sıradan bir kullanıcı
              kendini moderatöre yükseltebiliyordu. `profiles_update_own`ın
              `with check`'ine role'ün değişmemesi şartı eklenerek
              kapatıldı. Gerçek cihazda uçtan uca doğrulandı
              (`moderation_journey_test.dart`), tüm test katmanları
              (129 pgTAP + 65 adapter + 94 core + 115 widget + 6 E2E
              dosyası) yeşil.
              [2026-09-06, devam] Backlog taramasında ikinci bir gerçek
              eksiklik bulundu: "route_media cascade Storage'ı atlıyor"
              maddesi yanlış çerçevelenmişti — asıl eksik uygulamada rota
              SİLME eyleminin HİÇ OLMAMASIYDI (Sprint 4.3'ün kendi kabul
              kriteri bunu açıkça istiyordu). `RoutesPort.deleteRoute`
              eklendi (önce Storage'daki fotoğraflar, sonra rota satırı),
              `RouteDetailScreen`'e sahibin gördüğü bir "Sil" ikonu.
              Gerçek adapter testi + gerçek cihaz E2E adımıyla
              doğrulandı.
SPRINT:       2.1 (Keşif ve filtre) VE 2.2 (sosyal sinyal) tamamlandı —
              `discover_routes` RPC'si, keşif ekranı, `route_stars`/
              `route_comments`/`reports`/`user_blocks` + RLS, rota detay
              ekranı (optimistic yıldızlama, yorumlar, rapor/engelle),
              gerçek hotness formülü (Hacker News gravity, star_count
              üzerinden — tam wilson-score view_count gerektiriyor, henüz
              takip edilmiyor, bkz. docs/backlog.md).
              2.3 (Profil) tamamlandı — `ProfilePort`/`RoutesPort.
              getUserRoutes`, profil ekranı (RLS zaten doğru görünürlüğü
              sağlıyor: kendi profilinde taslak dahil, başkasınınkinde
              sadece yayınlanmış — yeni migration/RLS GEREKMEDİ). Profil
              düzenleme/avatar yükleme bilerek yok (docs/backlog.md).
              2.4 (Erişilebilirlik geçişi) tamamlandı —
              docs/01_MIMARI_VE_TEKNOLOJI.md Prensip 6'nın dört maddesi
              gerçekten doğrulandı, varsayılmadı: (1) ikon butonlarında
              tooltip/semantic label — tüm `apps/mobile/lib` grep'lendi,
              TEK eksik (rota detayının yorum gönder butonu) bulunup
              düzeltildi; (2) 48dp dokunma hedefi — hiçbir yerde custom
              `minimumSize`/`constraints` override'ı yok, Material
              varsayılanları geçerli; (3) kontrast ≥4.5:1 — `wf_colors.dart`
              başarı/uyarı renk çiftleri elle WCAG formülüyle hesaplandı,
              en düşüğü 4.87:1 (uyarı/açık), hepsi geçiyor, ana palet zaten
              `ColorScheme.fromSeed`'den (M3 kendi kontrast garantisi); (4)
              `MediaQuery.textScaler` hiçbir yerde clamp'lenmiyor + yeni bir
              widget testi (%200 ölçekte harita→keşif→detay→profil akışı)
              taşma olmadan geçiyor.
              [2026-08-18] Faz 2 sonrası dört iş PARALEL yürütüldü (izole
              git worktree'lerde, tek tek doğrulanıp main'e merge edildi):
              (a) backlog temizliği — `ProfilePort.updateProfile` (görünen
              ad düzenleme) + `discover_routes`'a `radiusM` parametresi ve
              keşif ekranında 5/15/30/50km çip satırı (her ikisi de
              docs/backlog.md'den kaldırıldı); (b) `connectivity_banner_
              test.dart`'ın Sprint 1.4'ten beri açık olan 3-testlik hang'i
              GERÇEKTEN çözüldü — kök neden test dosyasındaki
              `void dispose() => _controller.close();` idi (Dart'ta void ok
              gövdesi runtime dönüş değerini SİLMİYOR, `addTearDown`
              tear-off'u bunu bekliyordu, `container.dispose()`'un LIFO
              sırasında SONRA çalışması yüzünden hiç tamamlanmıyordu) —
              ÜRETİM KODUYLA (ConnectivityBanner/isConnectedProvider/
              AnimatedSwitcher) hiç ilgisi yoktu, güvenlik ağı
              `flutter_test_config.dart` artık gereksiz, silindi; (c) Faz
              2'nin (0004/0005 migration'ları, yeni adapter'lar) tam bir
              security-auditor incelemesi — KRİTİK/YÜKSEK bulgu yok, 1 ORTA
              bulgu (`user_blocks` sadece OKUMA yönünü kapsıyordu, YAZMA
              yönünü değil — engellenen biri hâlâ engelleyenin rotasını
              yıldızlayabiliyor/yorum yapabiliyordu) `0006_
              block_enforcement.sql` ile düzeltildi VE gerçek pgTAP testiyle
              doğrulandı (İLK deneme, `user_blocks` üzerindeki KENDİ RLS'i
              yüzünden çalışmadı — engellenen kullanıcı "kim beni
              engelledi"yi RLS gereği göremiyordu, bu yüzden alt sorgu hep
              boş dönüyordu; çözüm bir `security definer is_blocked_by()`
              fonksiyonu — tam blok listesini sızdırmadan tek bir boolean
              döner, misilleme riskini önlemek için blok listesi
              engellenene hâlâ AÇILMADI); 1 DÜŞÜK bulgu (`reports.
              target_id` hiçbir tabloya karşı doğrulanmıyor, Faz 4'ün
              moderasyon hattı yazılırken ele alınmalı) docs/backlog.md'ye
              eklendi. (d) Faz 3 Sprint 3.1'in SADECE cihaz gerektirmeyen,
              tam test edilebilir çekirdeği: `NavState`/`NavEvent` sealed
              hiyerarşisi + exhaustive `reduce()` (packages/core/lib/logic/
              nav_reducer.dart), Valhalla manevra ayrıştırma (`Maneuver`,
              `RouteSegment.maneuvers` — önceden atılıyordu), nokta-çoklu
              çizgi rota-dışı mesafe hesabı (packages/core/lib/logic/
              path_distance.dart, 25m yaya eşiği). UI/Riverpod/TTS/arka
              plan konum YOK — sonraki Faz 3 sprint'lerinin işi.
              [2026-08-18] Faz 3'ün cihaz-bağımsız 4 alt işi PARALEL yürütüldü
              (izole git worktree'lerde, her biri bağımsız test edilip main'e
              tek tek merge edildi): (e) heading sensörü — `HeadingPort` +
              `flutter_compass` adapter'ı + dairesel-ortalama (unit-vector)
              EMA yumuşatma (`HeadingSmoother`, alpha=0.35) — naif lineer
              ortalamanın 359°/1° gibi wraparound durumlarında ~180° yanlış
              sonuç verdiği not edildi, gerçek çözüm unit-vector ortalaması;
              (f) GPX 1.1 içe/dışa aktarma — `writeGpx`/`parseGpx`
              (packages/core/lib/logic/gpx.dart), rota düzenleyiciye
              paylaş/dosya-seç butonları; (g) arka plan konum altyapısı —
              `BackgroundLocationPort` + `GeolocatorBackgroundLocationAdapter`
              (Android foreground-service bildirimi + iOS
              `allowBackgroundLocationUpdates`, ikisi de "her zaman" izni
              YOKKEN foreground-only fallback'e düşüyor, crash etmiyor) +
              gerekli Android/iOS izin bildirimleri — BİLEREK hiçbir ekrana
              bağlanmadı (docs/backlog.md, aktivasyon fiziksel cihaz testi
              gerektiriyor). Üçü de gerçek testleriyle (adapter/unit)
              doğrulanıp merge edildi. Dördüncü iş (h) — Sesli yönlendirme
              (TTS) + navigasyon ekranı — de bitti ve merge edildi:
              `TtsPort`/`FlutterTtsAdapter` (flutter_tts 4.2.5), `Navigation
              Controller` (Riverpod `Notifier<NavState>`, tek global örnek)
              gerçek `LocationPort.positionStream()`'i mevcut saf `reduce()`'a
              besliyor ve manevra/rota-dışı/varış değişikliklerini TTS ile
              okuyor; `NavigationScreen` (design_system, `/navigation` rotası)
              her `NavState` varyantını render ediyor. "Navigasyonu başlat"
              giriş noktası (rota detayı/düzenleyiciden tetikleme) BİLEREK bu
              işin kapsamı dışında bırakıldı. Merge sırasında `adapters.dart`
              barrel'ında beklenen bir çakışma (üç ayrı iş aynı satıra
              export eklemişti) elle çözüldü; ayrıca merge SONRASI `melos
              analyze` önce l10n getter'ları eksik diye 12 hatayla başarısız
              oldu — kök neden merge'ün ARB dosyalarını (app_tr.arb/app_en.arb)
              doğru birleştirmesine rağmen üretilen `app_localizations_*.dart`
              dosyalarının yeniden üretilmemiş olmasıydı, `flutter gen-l10n`
              ile düzeltildi (bu üretilen dosyalar git'te takip edilmiyor).
              Faz 3 Sprint 3.1'in bu 5 parçası (nav-reducer + heading + gpx +
              arka plan konum + TTS/UI) artık main'de, hepsi kendi
              testleriyle doğrulandı (core 84 test, mobile 82 test).
              [2026-08-18] Kullanıcı ücretli/API-anahtarı gerektiren işleri
              (MapTiler'a bağımlı offline harita indirme, RevenueCat/iyzico/
              Paddle) BİLEREK ATLAYIP roadmap'in kalan ÜCRETSİZ iki parçasını
              istedi — iki iş yine paralel worktree'lerde yürütülüp merge
              edildi: (i) harita döndürme — `MapPort.setBearing(double)`
              (yeni port metodu, `MapLibreMapAdapter`'da `moveCamera(Camera
              Update.bearingTo(...))` ile anlık/animasyonsuz uygulanıyor),
              harita ekranında varsayılan KAPALI bir "yön takibi" FAB'ı,
              `smoothedHeadingProvider` (StreamProvider.autoDispose, ZATEN
              var olan `HeadingSmoother`'ı besliyor) SADECE takip AÇIKKEN
              `ref.listen` ile dinleniyor (CLAUDE.md kural 4 — harita
              sahibi widget'ta `ref.watch` yasağı korunuyor, ayrıca bu
              sayede varsayılan davranış hiç değişmediğinden mevcut
              widget_test.dart testleri DOKUNULMADAN geçmeye devam etti).
              Bilinen sınırlama (backlog'a eklendi): manyetik sapma
              (declination) telafisi yok, Android `TYPE_ROTATION_VECTOR`
              manyetik kuzeye göre, iOS `trueHeading` coğrafi kuzeye göre —
              ikisi arasındaki (Türkiye'de birkaç derecelik) fark şimdilik
              düzeltilmiyor. (ii) navigasyon giriş noktası + GERÇEK
              yeniden rotalama — rota düzenleyicisine "Navigasyona başla"
              butonu (plan hazır olunca aktif, `NavigationController.start
              (plan, mode: ...)` çağırıp `/navigation`'a `push` ediyor);
              `NavigationController` artık `NavRerouting`'e YENİ girişi
              izleyip gerçekten `RoutingPort.route()`'u (mevcut konum →
              planın SON noktası) tekrar çağırıyor, başarılıysa
              `RouteRecalculated` dispatch ediyor, başarısızsa TTS ile
              hata okuyup durumda kalıyor (ÖNCEDEN: `NavRerouting`
              durumu saf reducer tarafından doğru tespit ediliyordu ama
              hiçbir üst katman gerçekten Valhalla'ya tekrar sormuyordu —
              artık soruyor). Bilinen sınırlama: reroute sadece SON
              hedefe gidiyor, çoklu ara-nokta (via-waypoint) farkında
              değil; başarısız reroute sonrası otomatik yeniden deneme YOK
              (kasıtlı — ağ sürekli çökükken API'yi dövmemek için), ikisi
              de docs/backlog.md'de. İki iş de birbirinden İZOLE dosyalara
              dokunduğundan (harita ekranı vs. navigasyon/editör) merge'ler
              çakışmasız (ikincisi fast-forward, biri sadece ARB
              dosyalarında otomatik 2 satırlık merge) tamamlandı.
              [2026-08-22] İki paralel worktree işi daha (`task/trip-
              recording`, `task/reroute-waypoints`) main'e merge edildi:
              (j) iz kaydı + GPX dışa aktarma + rota kapsama oranı —
              `TrackPoint` (yeni domain tipi, `Waypoint`'ten kasıtlı
              ayrı), `NavigationController.start()`'tan `NavArrived`'a
              kadar her `LocationTick` `recordedTrack`'e ekleniyor;
              `writeGpxTrack` (GPX 1.1) + varış ekranında "izi GPX olarak
              kaydet/paylaş" düğmesi; `onRouteFraction` (map matching,
              nokta-bazlı — bkz. backlog) varış özetinde % olarak
              gösteriliyor. Konum kaynağı bu işle `LocationPort`'tan
              `BackgroundLocationPort`'a geçti (arka plan konum artık
              GERÇEKTEN bağlı, ama fiziksel cihaz doğrulaması hâlâ yok,
              backlog güncellendi). (k) reroute artık çoklu ara-noktayı
              (via-waypoint) atlamıyor — `RoutePlan.segments`'in zaten
              taşıdığı orijinal waypoint sınırlarından türetilen
              `_waypoints`, `_reroute()`'ta `[güncel konum, ...kalan
              ara-noktalar, nihai varış]` ile isteğe ekleniyor (ÖNCEDEN
              sadece son noktaya gidiyordu). Bilinen sınırlama: hangi
              ara-noktaların çoktan geçildiği izlenmiyor (backlog'da).
              İki iş `navigation_providers.dart`/`navigation_controller_
              test.dart`'ta ORTAK dosyalara dokunuyordu — git `ort`
              stratejisi ikisini de ÇAKIŞMASIZ otomatik birleştirdi,
              elle inceleme ile de `_track`/`_waypoints` alanlarının
              birbirinden bağımsız çalıştığı doğrulandı. Ayrıca bu
              oturumda iki eski backlog maddesi ÇÖZÜLMÜŞ ama hiç
              işaretlenmemiş bulundu (harita döndürme, navigasyonu
              başlat giriş noktası) — düzeltildi. Format/analyze/tam CI
              test seti (`--exclude-tags=valhalla,golden`, gerçek yerel
              Supabase + Docker'a karşı) yeşil: core 93 test, mobile 101
              test.
              [2026-08-23] Backlog önem sırasına göre üç iş daha main'e
              alındı: (l) GPX içe aktarmada dosya seçici artık `FileType.
              custom, allowedExtensions: ['gpx']` — ÖNCEKİ `FileType.any`
              kararının gerekçesi ("iOS'ta ek UTI bildirimi gerekebilir")
              `file_picker_darwin`'in kendi iOS kaynağı okunarak
              YANLIŞLANDI (`UTType(filenameExtension:)` çalışma anında
              dinamik çözülüyor, Info.plist gerekmiyor). (m) security-
              auditor'ın ORTA bulgusu (`upsert_draft_route`'un "her zaman
              kendi aktif taslağı" varsayımı GARANTİ EDİLMİYORDU — OS
              yedekleme/geri yükleme aynı draftId'yi başka cihaza taşıyıp
              sessiz veri kaybına yol açabiliyordu) düzeltildi: upsert
              öncesi sunucudaki `routes.updated_at` SELECT edilip yerel
              taslağın `updatedAt`'iyle (artık outbox payload'ına ve
              `RouteDraftRepository.saveDraft`'a aynı zaman damgasıyla
              geçiyor) karşılaştırılıyor, sunucu daha yeniyse üzerine
              yazılmıyor (`StateError` → `OutboxSyncService` zaten
              `markFailed`'e çeviriyor). Native backup-exclusion (kök
              nedenin kendisi) BİLEREK kapsam dışı, backlog'da. (n)
              başarısız reroute sonrası otomatik yeniden deneme:
              `NavigationController`'a (saf `NavState`'e DOKUNMADAN)
              `LocationTick.timestamp` tabanlı 15sn'lik bir `kRerouteRetry
              Threshold` eklendi — `NavRerouting`'de takılı kalan
              kullanıcı artık hareket etmeye devam ettikçe otomatik
              yeniden denenir, deneme sayısı sınırı YOK (eşiğin kendisi
              zaten tick-başına dövmeyi engelliyor). Üçü de paralel
              worktree'lerde ayrı ajanlarla yürütülüp incelendi, main'e
              sırayla merge edildi (birbirleriyle dosya çakışması yok);
              format/analyze/tam CI test seti her adımda ve son halde
              yeşil.
              [2026-08-28] Backlog'daki kod ile kapatılabilecek 7 madde
              tamamlandı: (a) NavRerouting'in 10sn eşiği artık
              NavigationController'a enjekte edilen bir fake-clock ile
              organik olarak test ediliyor; (b) onRouteFraction
              nokta-bazlıdan mesafe-ağırlıklıya çevrildi; (c) CI'ya
              grep-tabanlı hardcoded string kontrolü eklendi
              (scripts/check_hardcoded_strings.sh); (d) discover_routes
              LIMIT/OFFSET yerine keyset (hotness+created_at+id cursor,
              `0007_discover_routes_keyset.sql`) sayfalamaya geçti; (e)
              getUserRoutes (profil) AYNI keyset desenine geçti; (f)
              hotness artık gerçek wilson_lower_bound(star_count,
              view_count) kullanıyor (`0008_route_view_count.sql`, yeni
              view_count sayacı + increment_route_view RPC'si); (g)
              avatar yükleme Supabase Storage ile eklendi
              (`0009_avatar_storage.sql`, file_picker'ın yerleşik
              FileType.image'ı, yeni paket gerekmedi). Bilerek atlanan
              3 madde: kişiselleştirme skoru (Faz 4'ün sosyal grafiğine
              bağımlı), declination telafisi (fiziksel cihaz gerektiriyor),
              PDR/activity recognition (spekülatif, gerçek ihtiyaç yok).
              Ardından Faz 4 sprint planı çıkarıldı
              (docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2b, 5 sprint:
              takip/takipçi → akış+kişiselleştirme → rota medyası →
              moderasyon → bildirimler) ve Sprint 4.1 (takip/takipçi)
              uygulandı: `follows` tablosu + RLS (`0010_follows.sql`,
              route_stars/user_blocks'un AYNI desenleri — unique+check
              kısıtı, is_blocked_by() ile engellenen birini takip
              edememe, follower_count/following_count denormalize
              sayaçları), SocialPort'a followUser/unfollowUser/
              isFollowing eklendi, ProfileScreen'e optimistic UI ile
              çalışan bir takip düğmesi + sayaç gösterimi eklendi
              (RouteDetailController.toggleStar'ın AYNI "anında doldur,
              geri al" deseni). pgTAP 51 test, core/adapters/mobile
              tam test seti (core 94, adapters 45, mobile 107) yeşil.
              [2026-08-28] Sprint 4.2 (Akış + kişiselleştirme skoru) bitti.
              `0011_discover_personalization.sql`: yeni `app_config`
              tablosu (key/value, ağırlıklar buradan okunuyor — spec'in
              "A/B test edilebilir" isteği), `discover_routes` artık
              `final_score = w_hotness×hotness + w_proximity×proximity_
              score + w_affinity×affinity_score` döndürüyor
              (proximity_score doğrusal mesafe oranı, affinity_score
              Sprint 4.1'in follows tablosuna dayalı ikili sinyal) ve
              keyset cursor'ı ham hotness yerine final_score taşıyor
              (final_score sorguya özgü, önceden hesaplanıp
              saklanamadığından). `0012_following_feed.sql`:
              `get_following_feed` RPC'si — SADECE takip edilenlerin
              rotalarını kronolojik döner, kişiselleştirme skoru
              kullanmıyor (zaten "kime öncelik ver" sorusu yok). Yeni
              `apps/mobile/lib/features/feed/` (Discovery'nin AYNI
              deseni: state/controller/screen, `UserRoutesCursor`'a
              `RouteSummary` için ikinci bir factory eklendi, üçüncü bir
              cursor tipi icat edilmedi), harita ekranına "akış" FAB'ı.
              pgTAP 59 test (8 yeni), core 94, adapters 45, mobile 108
              test (2 yeni) — hepsi yeşil.
              [2026-08-28] Sprint 4.3 (Rota fotoğrafı/videosu) bitti.
              `0013_route_media.sql`: `route_media` tablosu (avatar
              Storage deseninin AYNISI, TEK fark yol düzeni —
              `{route_id}/{rastgele_ad}.{ext}`, bir rotanın BİRDEN FAZLA
              fotoğrafı olabildiğinden) + RLS (`routes_select_published_
              or_own`'un AYNI görünürlük kuralı: yayınlanmış herkese,
              taslak sadece sahibine), `route-media` public bucket'ı.
              `RoutesPort`'a `getRouteMedia`/`addRouteMedia`/
              `deleteRouteMedia` eklendi — `deleteRouteMedia` ÖNCE
              Storage nesnesini, SONRA DB satırını siliyor (doğru sıra).
              `RouteDetailScreen`'e basit bir yatay galeri + (SADECE rota
              sahibiyken) "ekle" karesi/silme rozeti eklendi —
              `ProfileScreen`'in avatar yükleme deseninin AYNISI, yeni
              paket gerekmedi. **Bilinen sınırlama** (sprint'in kendi
              acceptance kriterinin ÖNGÖRDÜĞÜ bulgu, docs/backlog.md'ye
              işlendi): bir rota SİLİNİRSE `route_media` DB satırları
              CASCADE ile gider ama Storage'daki GERÇEK dosyalar SİLİNMEZ
              (saf SQL trigger bunu yapamaz, Storage'ın HTTP API'si
              gerekir) — pratikte ZARARSIZ, çünkü uygulamada HİÇ "rota
              sil" özelliği yok. Widget testinde `Image.network`'ün bu
              ortamda GERÇEK bir ağ isteği atıp 400 ile reddedildiği
              keşfedildi (Flutter'ın kendi test-binding davranışı) — dolu
              bir galeriyi widget testinde doğrulamak yerine sadece
              "ekle" karesinin `isOwner`'a göre görünürlüğü test edildi,
              GERÇEK upload/list/delete döngüsü Dart adapter testinde
              (gerçek Storage'a karşı) doğrulandı. pgTAP 66 test (7 yeni),
              core 94, adapters 46, mobile 109 test (1 yeni) — hepsi yeşil.
              [2026-08-28] Sprint 4.4 (İçerik moderasyon hattı) bitti.
              Emre'nin kararıyla moderatör rolü `profiles.role` sütunu
              (ayrı bir `moderators` tablosu değil). `0014_moderation.sql`:
              Faz 2'nin DÜŞÜK bulgusu (reports.target_id doğrulanmıyordu)
              bir BEFORE INSERT trigger'la çözüldü; reports'a status
              (pending/reviewed/actioned) + 24 saatlik SLA
              (`sla_deadline_at`, `is_overdue`, saatlik `pg_cron` job'ı
              `recompute_route_hotness`'ın AYNI deseni) eklendi; minimal
              bir kötü-kelime taraması yorum/rota başlığı için SİSTEM
              raporu (`reporter_id = null`) üretiyor. Moderatörler TÜM
              raporları görüp durumunu güncelleyebiliyor
              (`reports_select_moderator`/`reports_update_moderator`),
              sıradan kullanıcılar (raporu açan dahil) SADECE kendi
              raporunu görür, DEĞİŞTİREMEZ.

              **[KRİTİK — güvenlik, canlı test edilip DÜZELTİLDİ]**
              `profiles.role` eklenince, `0002_profiles.sql`'in
              tablo-geneli `grant update` + `profiles_update_own` RLS'i
              BİRLEŞİNCE herhangi bir kullanıcı KENDİ rolünü
              'moderator'a yükseltebilirdi — gerçek bir pgTAP testiyle
              DOĞRULANDIKTAN sonra tablo-geneli grant geri alınıp SADECE
              `display_name`/`avatar_url`'e yeniden verildi. Ayrıca
              `service_role`'ün BYPASS RLS özelliğinin TABLO SEVİYESİ
              grant'ları ATLAMADIĞI (bu projede daha önce hiçbir tabloda
              `service_role`'e açık grant verilmemişti) bir Dart adapter
              testinin GERÇEKTEN başarısız olmasıyla keşfedildi —
              `service_role`'e `profiles.role` için açık bir grant
              eklendi. `SocialPort.updateReportStatus`'ta AYRI bir gerçek
              bulgu: RLS'in UPDATE'te reddi (insert'in AKSİNE) sessizce 0
              satır etkiler, hata FIRLATMAZ — adapter `.select()` ile
              etkilenen satır sayısını kontrol edip 0 ise KENDİSİ
              `SocialActionNotAllowed` üretiyor.

              Yeni `apps/mobile/lib/features/moderation/` (Discovery'nin
              AYNI deseni), `ProfileScreen`'e SADECE kendi profilinde VE
              `Profile.isModerator` iken görünen bir giriş noktası
              eklendi — gerçek yetki kontrolü HER ZAMAN RLS'te. pgTAP 77
              test (11 yeni, güvenlik regresyon testi dahil), core 94,
              adapters 47 (2 yeni), mobile 111 test (3 yeni) — hepsi
              yeşil. **Faz 4'ün 5 sprintlik planı artık TAMAMEN bitti**
              (kalan: Sprint 4.5 bildirimler, önce bir ADR — sağlayıcı
              seçimi — gerektiriyor).
              [2026-08-28] Sprint 4.5 KODLANMADAN önce **ADR-0009**
              (`0009-push-bildirim-mimarisi.md`) yazıldı — sprint planının
              kendi şartıydı ("önce bir ADR gerekir"). Karar: **FCM HTTP v1
              + `firebase_messaging` + Supabase Edge Function**, `Notification
              Port` arkasında. Elenenler: OneSignal (zincire ÜÇÜNCÜ bir veri
              işleyen ekliyor — bu projenin gizlilik duruşuyla çelişiyor),
              `push` paketi (19 aydır yayın yok → ADR-0005'in KENDİ "6 ay
              commit yok = eleme" kriterini ihlal ediyor), UnifiedPush
              (iOS desteği yok + kalıcı bildirim gerektiriyor). Kararı
              çevreleyen üç kısıt GERÇEKTEN doğrulandı, varsayılmadı:
              (a) `dart pub add --dry-run firebase_messaging` bu depoda
              çalıştırıldı — TEMİZ çözümlendi (7 paket: firebase_core 4.14.0,
              firebase_messaging 16.6.0 + arayüzler), yani riverpod_generator
              ve drift_dev'i öldüren analyzer <13.0.0 tavanına ÇARPMIYOR;
              (b) `pg_net 0.20.4` yerel Postgres'te MEVCUT → Supabase'in
              resmi DB-webhook→Edge Function tarifi bu projede uygulanabilir;
              (c) APNs `.p8` anahtarı ÜCRETLİ Apple Developer üyeliği
              gerektiriyor → **iOS push $99'a kilitli**, bu yüzden Sprint 4.5
              ANDROID-ÖNCE planlandı. ADR ayrıca 4 yeni backlog maddesi
              üretti (en önemlisi: KVKK aydınlatma metni — BETA BLOKLAYICI).
              Gönderim yolu için FastAPI DEĞİL Edge Function seçildi
              (services/api hiç deploy edilmedi, Fly.io ~$15/ay PoC
              bütçesinde yok; Edge Functions Supabase Free'ye dahil).
              Bu vesileyle `docs/adr/0000-sablon.md` de güncellendi: mevcut
              Türkçe başlıklar KORUNDU (ADR-0001…0008 ile tutarlılık) ama
              MADR 4.0'dan YAML ön-bilgi + "Karar etkenleri" + "Doğrulama",
              Y-Statement'tan tek cümlelik özet eklendi. Projeye özgü
              "Kapı tipi" ve "Yeniden değerlendirme tetikleyicisi" korundu.
              Eski ADR'lar GERİYE DÖNÜK dönüştürülmedi (gereksiz churn).
              [2026-08-29] Sprint 4.5 KODLANDI (ADR-0009 uygulandı):
              `push_tokens`/`notifications` tabloları + RLS (ikisi de
              ENABLE+FORCE, `notifications` istemciden SADECE `read_at`
              güncellenebilir — `profiles.role` sızıntısıyla AYNI sınıf
              hatayı baştan önlemek için column-level grant), `follows`/
              `route_comments` INSERT trigger'ları (kendine bildirim YOK),
              `notifications` INSERT → Vault'tan okunan URL/sır ile
              `net.http_post` webhook (sır migration'a GÖMÜLMEDİ). `push`
              Edge Function (Deno): paylaşılan sır doğrulaması, FCM HTTP
              v1'e Web Crypto ile elle imzalanan RS256 JWT + OAuth2 (ekstra
              kütüphane yok), geçersiz token temizleme. Webhook zincirinin
              TAMAMI (`trigger → pg_net → Edge Function → sent_at`)
              `supabase functions serve` ile lokalde UÇTAN UCA doğrulandı
              (`http://kong:8000/functions/v1/push` — pg_net'in DB
              konteynerinden Kong'a Docker network'ü üzerinden ulaştığı
              gerçek URL, canlı bulundu) — SADECE gerçek FCM/OAuth2 çağrısı
              doğrulanamadı (gerçek Firebase projesi/servis hesabı yok,
              bkz. backlog). `NotificationPort` + `FirebaseNotificationAdapter`
              (`firebase_messaging` SADECE bu dosyada; constructor Firebase'e
              dokunmuyor — `listNotifications`/`markAsRead` bu sayede
              Firebase kurulumundan bağımsız, gerçek local Supabase'e karşı
              test edilebiliyor). `NotificationsScreen` + `ProfileScreen`'e
              giriş ikonu + giriş/çıkışta otomatik push token kaydı/silme +
              bildirime dokununca doğru ekrana yönlendirme (main.dart).
              Yan bulgu: firebase_messaging eklenince iOS'un SPM/CocoaPods
              entegrasyonu pod kaynağını `apps/mobile/build/` altına
              kopyalamaya başladı, bu da `melos format/analyze`'ı kırdı —
              `analysis_options.yaml`'a `**/build/**` exclude'u eklendi.
              pgTAP 91 test (14 yeni), core/adapters/mobile testleri hepsi
              yeşil (adapters +3 yeni Firebase adapter testi, mobile 111).
              Kod tarafı TAMAM ama Sprint 4.5'in kabul kriteri ("gerçek
              cihaza push düşer") HENÜZ karşılanmadı — gerçek Firebase
              projesi/`google-services.json` gerekiyor, backlog'a eklendi.
SON ADR:      0009 (Push bildirim mimarisi — FCM v1 + Supabase Edge Function)
              — "Kabul edildi" (2026-08-28, Emre). Sprint 4.5 kodlandı,
              kabul kriteri gerçek Firebase projesi kurulunca doğrulanacak.
              [2026-08-29] docs/backlog.md'deki dedike oturum bekleyen
              `route_editor_controller_test.dart` flaky CI kaydı ele
              alındı: kod okunarak KANITLANABİLİR bir hata bulundu
              (undo/redo, deleteWaypoint, moveWaypoint testleri son
              mutasyondan sonra `settleDebounce`'ı awaitlemeden bitiyordu,
              `tearDown()` container'ı dispose etmeden ÖNCE gerçek bir
              10ms Timer askıda kalıyordu) ve düzeltildi + settleDebounce
              payı 30ms→300ms büyütüldü. Kesin kök neden kanıtlanamadı
              (gerçek zaman tabanlı, yerelde tekrarlanmıyor) ama düzeltme
              sonrası main gerçek bir CI çalışmasıyla (33244107415)
              yeşile döndü — tekrar kırmızı görülürse bu yetersiz kalmış
              demektir, bkz. docs/backlog.md.
              [2026-09-03] Kök neden ANLAŞILDI (önceki iki timing-payı
              denemesi yanlış tarafı büyütüyordu — yarış testin SONUNDA
              değil, ardışık senkron mutasyonlar ARASINDA gerçek zamanın
              OS preemption'ıyla ilerleyebilmesindeydi). `Debouncer`'a
              enjekte edilebilir bir `TimerFactory` eklenip test dosyası
              GERÇEK Timer'a hiç bağımlı olmayan bir `ManualTimerFactory`
              ile senkron/deterministik tetiklemeye geçirildi — backlog'un
              önerdiği `fake_async`'ten farklı, isolate mesajlaşma çakışma
              riski taşımayan bir yaklaşım. Detay ve "GERÇEK CI'da henüz
              doğrulanmadı" uyarısı için bkz. docs/backlog.md > Teknik borç.
              [2026-09-04] Bu düzeltme main'e push edildikten sonra İKİ
              ayrı GERÇEK CI çalışması (33809275023, 33811514077 — ikincisi
              route_editor'a hiç dokunmayan bir Faz 5 değişikliğiyle)
              uçtan uca YEŞİL bitti. Kök nedenin (real-time Timer
              bağımlılığı) mantıksal olarak TAMAMEN kaldırılmış olmasıyla
              birleşince docs/backlog.md'deki madde KAPALI işaretlendi —
              tekrar kırmızı görülürse bu kaydı geçersiz say, yeniden aç.
              [2026-09-04] Faz 5, Sprint 5.1 (Overpass POI çıkarma hattı)
              koda geçildi ve TAMAMLANDI — `infra/supabase/migrations/
              0016_poi_ingest.sql` (`pois` tablosu, unique(source,
              osm_type, osm_id) — bir node ve bir way AYNI sayısal id'yi
              taşıyabildiği için osm_id TEK BAŞINA yetersiz) +
              `infra/supabase/functions/poi-ingest/index.ts` (push
              fonksiyonunun Deno/TS deseni tekrar kullanıldı). Pilot bbox
              (Ankara/Çankaya — Bahçelievler/Beşevler/Emek, Nominatim'den
              doğrulanan idari sınırlardan türetildi: güney 39.905 batı
              32.805 kuzey 39.940 doğu 32.840) ile GERÇEK Overpass API'ye
              karşı canlı doğrulandı: `supabase functions serve` + gerçek
              bir POST çağrısıyla 349 gerçek POI (246 natural, 83 cafe,
              17 historic, 3 museum) çekilip yazıldı; AYNI çağrı ikinci
              kez yapılınca satır sayısı 349'da SABİT kaldı (upsert
              idempotency'si sentetik pgTAP verisiyle DEĞİL, gerçek
              Overpass verisiyle kanıtlandı). Canlı test sırasında GERÇEK
              bir hata yakalandı: Deno'nun varsayılan `fetch` User-Agent'ı
              ile Overpass `406` döndürüyordu (AYNI sorgu curl'ün
              varsayılan UA'sıyla 200'dü) — açıklayıcı bir `User-Agent`
              header'ı eklenerek düzeltildi (bkz. index.ts'in doc'u).
              pgTAP: `infra/supabase/tests/poi_ingest_test.sql` (6 test —
              unique constraint hem aynı hem farklı osm_type için, public
              select, service_role-only write) dahil 12 dosya/97 test
              yerelde `supabase test db` ile yeşil.
              [2026-09-04] Sprint 5.2 (kümeleme + küme içi seçim) koda
              geçildi ve TAMAMLANDI — `infra/supabase/migrations/
              0017_poi_clustering.sql`: `select_poi_clusters` SQL
              fonksiyonu, `ST_ClusterDBSCAN` ile (zaten kurulu PostGIS,
              YENİ extension GEREKMEDİ — H3 BİLEREK eklenmedi, backlog'a
              not düşülmedi bile çünkü ST_ClusterDBSCAN yeterli çıktı).
              Küme içi seçim round-robin (kategori bazlı sıra + OSM tag
              zenginliği popülerlik vekili) — §7.6 madde 3'ün "tek
              kategoriye yığılmasın" kriterini SAĞLIYOR: gerçek pilot
              veride (349 POI) 7 gerçek yürünebilir küme bulundu, en büyük
              kümelerden biri (id=0) 4 kategorinin HEPSİNİ karışık
              içeriyor, toplam 40 POI seçildi — canlı doğrulandı
              (`docker exec ... psql`, gerçek sorgu sonucu). [BİLİNEN
              SINIRLAMA — bilerek, dokümante] `ST_Transform(...,32636)`
              (UTM 36N) SABİT KODLANDI, sadece Ankara pilot bölgesi için
              doğru — ikinci bir pilot şehir eklenirse bbox'a göre UTM
              dilimi SEÇİLEBİLİR hale getirilmeli, tek şehirle test
              edilemeyen bir genelleme şimdiden YAPILMADI.
              pgTAP: `infra/supabase/tests/poi_clustering_test.sql` (6
              test — sentetik 12 POI'lik sıkı bir kümede round-robin'in
              TAM OLARAK beklenen dağılımı ürettiği elle hesaplanıp
              doğrulandı: 2 cafe + 1 historic + 1 museum + 5 natural = 9,
              izole POI hiç seçilmiyor, min_points büyütülünce küme hiç
              oluşmuyor) dahil 13 dosya/103 test yerelde yeşil.
              [2026-09-04] Sprint 5.3 (TSP + Valhalla geometri + taslak
              rota) koda geçildi ve TAMAMLANDI — `infra/supabase/
              migrations/0018_ai_route_draft.sql` (AI sistem hesabı +
              `validate_ai_route_geom` fonksiyonu) + `infra/supabase/
              functions/ai-route-draft/index.ts` (nearest-neighbor+2-opt
              TSP, Valhalla `/route` çağrısı, polyline decode, doğrulama,
              `routes` INSERT). Lokal Valhalla (`infra/docker-compose.yml`,
              Türkiye OSM grafiği ÖNCEDEN kurulu — yeniden inşa GEREKMEDİ)
              `host.docker.internal:8002` üzerinden Edge Function'dan
              erişilebilir olduğu canlı doğrulandı.
              GERÇEK pilot veriyle (349 POI, Sprint 5.2'nin 7 kümesi) UÇTAN
              UCA çalıştırıldı: 6/7 küme gerçek Valhalla geometrisiyle
              `status='draft'`, `source='ai'` rotaya dönüştü (uzunluklar
              428m-5.1km, plana yakın). Canlı test SIRASINDA GERÇEK, önemli
              bir plan hatası bulunup düzeltildi: "kendini kesiyor mu"
              kontrolü ilk `ST_IsSimple` ile yazılmıştı — gerçek bir
              Anıtkabir kümesi rotasında (9 durak) bu, rotanın SADECE
              %0.9'u kendini tekrar ederken TAMAMINI reddetti (yakın
              POI'ler arası yürüyüş rotalarının bir miktar aynı yolu
              tekrar etmesi NORMAL — TEK girişli kompleksler özellikle).
              `ST_IsSimple` yerine `ST_UnaryUnion(ST_Node(...))` ile
              ölçülen bir "retrace oranı" (rotanın ne kadarının zaten
              yürünmüş zemini tekrar ettiği) kullanılıyor, sadece >%50'de
              reddediyor — bu eşik GERÇEK bir döngü senaryosuyla (aynı
              iki noktayı 5 kez gidip gelen bir rota, retrace=%75)
              doğrulandı. Ayrıca CANLI yakalanan İKİNCİ bir hata:
              `service_role`'ün `routes` tablosunda hiç GRANT'ı yoktu
              (0003_routes.sql sadece authenticated/anon'a vermişti) —
              0014_moderation.sql'in "BYPASSRLS tablo-düzeyi GRANT'ı
              DEĞİŞTİRMEZ" dersinin AYNISI, pgTAP'ta "permission denied"
              ile yakalanıp düzeltildi.
              pgTAP: `infra/supabase/tests/ai_route_draft_test.sql` (7
              test) dahil 14 dosya/110 test yerelde yeşil.
              [2026-09-04] Sprint 5.4 (AI rota anlatısı) BACKEND'i koda
              geçti — önce ADR-0010 yazıldı (Anthropic Claude Haiku
              seçildi; gerekçe ADR-0009'un aksine MALİYET DEĞİL — üç
              sağlayıcının da bu hacimde fiyatı ihmal edilebilir, GERÇEK
              2026-09 fiyatlarıyla WebSearch ile doğrulandı — ekosistem
              sürtünmesi belirledi: proje ZATEN Claude Code ile inşa
              ediliyor). Sprint 5.3'te ATLANMIŞ bir bağımlılık BURADA
              fark edildi ve düzeltildi: `ai-route-draft` TSP sıralı POI
              listesini sadece bellekte kullanıp ATIYORDU — LLM'in "şu
              POI'den şu POI'ye geç" diyebilmesi için bu bilgi GEREKLİ,
              yeni `route_ai_pois` tablosu (0019) + `ai-route-draft`'ın
              artık buna da yazması eklendi. `ai-route-narrate` Edge
              Function'ı (routes.title/description günceller, status'a
              HİÇ dokunmaz — ADR-0010 uygulama kuralı 3) yazıldı.
              GERÇEK pilot veriyle canlı doğrulandı: `route_ai_pois`
              7 rotanın TAMAMI için doğru POI sayısıyla dolduruldu;
              `ai-route-narrate` GERÇEKTEN çağrılıp `ANTHROPIC_API_KEY`
              yokken (bu ortamda GERÇEKTEN yok, `env | grep` ile
              doğrulandı) zararsızca no-op yaptığı kanıtlandı — ama GERÇEK
              bir LLM çağrısı bu oturumda HİÇ test EDİLEMEDİ (ADR-0009'un
              FCM/OAuth2 durumunun AYNISI), backlog'a eklendi. Canlı
              testte ÜÇÜNCÜ kez AYNI ders tekrarlandı: `service_role`'ün
              `routes`'ta UPDATE grant'ı yoktu (0018 sadece select/insert
              vermişti), pgTAP'ta yakalanıp 0019'a eklendi.
              **AI taslaklarını inceleyecek bir moderatör ekranı (mobil)
              HENÜZ YOK** — bu oturum SADECE backend'i (DB+Edge Functions)
              tamamladı, Flutter tarafı ayrı bir iş, backlog'a not düşüldü.
              pgTAP: `infra/supabase/tests/route_ai_pois_test.sql` (4
              test) dahil 15 dosya/114 test yerelde yeşil.
              [2026-09-04] Sprint 5.5'in (pgvector öneri) BACKEND'i koda
              geçti — ADR-0011 (Voyage AI, Anthropic embedding sunmadığı
              için — kendi tavsiyesi izlendi) yazıldı. `routes.embedding
              vector(1024)` sütunu + `similar_routes` fonksiyonu
              (`<=>` kosinüs mesafesi — plandaki `<->` L2'den BİLEREK
              sapıldı, metin embedding'i için standart tercih) +
              `route-embed` Edge Function'ı (0020_route_embeddings.sql).
              SENTETİK vektörlerle pgTAP'ta canlı doğrulandı: kontrollü
              üç vektörlü bir senaryoda (neredeyse-aynı, tam-ters,
              taslak) `similar_routes`'un GERÇEKTEN en yakını önce
              döndürdüğü, taslakları hiç döndürmediği kanıtlandı.
              `VOYAGE_API_KEY` yokken (bu ortamda gerçekten yok)
              `route-embed`'in zararsızca no-op yaptığı canlı doğrulandı
              — gerçek bir Voyage çağrısı bu oturumda test EDİLEMEDİ.
              **"Konum bazlı akıllı bildirim" (planın diğer yarısı)
              BİLEREK UYGULANMADI** — kullanıcı konumunun kalıcı
              saklanmasını gerektirir, bu projenin en dikkatli davrandığı
              konuya (KVKK, konum mahremiyeti) tek başına, gece yarısı
              verilecek bir karar DEĞİL; docs/backlog.md'ye ürün/hukuk
              kararı bekleyen açık bir madde olarak eklendi.
              pgTAP: `infra/supabase/tests/route_embeddings_test.sql`
              (3 test) dahil 16 dosya/117 test yerelde yeşil.
              **Faz 5'in 5 sprintlik planı artık TAMAMEN bitti** (kalan
              açık iş: iki API anahtarı — Emre'nin eklemesi — ve
              konum-bildirim ürün kararı, hepsi docs/backlog.md'de).
              [2026-09-04] Sprint 5.4'ün planında olup atlanan mobil
              parçası (AI taslakları moderatör ekranı) SONRADAN
              tamamlandı — `infra/supabase/migrations/
              0021_ai_draft_moderation.sql`: `routes_select_ai_draft_
              moderator`/`routes_update_ai_draft_moderator` RLS'i
              (`route_ai_pois` için de bir eşleniği). [KEŞFEDİLEN BOŞLUK]
              AI taslaklarının sahibi `wayfare_ai` sistem hesabı olduğu
              için `routes_select_published_or_own` (0003_routes.sql)
              onları ASLA kapsamıyordu — moderatörler bile ŞİMDİYE KADAR
              taslakları GÖREMİYORDU, tek yol service_role ile elle
              psql'di. `apps/mobile/lib/features/ai_drafts/`
              (`ModerationScreen`'in AYNI deseni) + `RoutesPort.
              listAiDrafts`/`moderateAiDraft` + `SupabaseRoutesAdapter` +
              profil ekranına giriş ikonu (`Icons.auto_awesome_outlined`).
              GERÇEK bir hata Dart adapter testiyle CANLI yakalandı:
              moderatör bir taslağı REDDEDİNCE (`status='removed'`),
              PostgREST'in `UPDATE...RETURNING`'i güncellenmiş satırı
              KENDİ SELECT politikasına karşı TEKRAR kontrol ediyor —
              `status='draft'` şartı artık uymadığından BOŞ dönüyordu,
              kod bunu "yetkisiz reddedildi" (`RouteNotFound`) sanıyordu;
              politika `status in ('draft','removed')`e genişletilerek
              düzeltildi ("onay" ("published") yolu bu hatayı
              GÖSTERMİYORDU çünkü published herkese zaten görünür —
              SADECE "reddet" yolu etkileniyordu, testin ikisini de AYRI
              AYRI denemesi sayesinde yakalandı).
              pgTAP: `ai_draft_moderation_test.sql` (6 test) dahil 17
              dosya/123 test. Dart: `supabase_routes_adapter_ai_drafts_
              test.dart` (5 test, gerçek Supabase'e karşı) + widget
              testi (2 test, AI taslakları ikonu görünürlüğü/navigasyonu)
              — mobil paket toplam 114 test, adapters paketi 57 test,
              hepsi yeşil. `melos analyze --fatal-infos` + `dart format`
              + hardcoded string kontrolü temiz.
BİLİNEN BORÇ: [2026-08-18] Simülatörde gerçek harita görüntüsü gelmiyor (düz
              yeşil/mavi şekiller) — bu BUG DEĞİL, `map_screen.dart`'ta zaten
              dokümante: MapTiler API anahtarı hiç sağlanmadı (Faz 0'da
              atlandı), `MapLibreStyles.demo`'ya düşüyor. Gerçek anahtar
              eklenince `--dart-define=MAPTILER_STYLE_URL=...` ile geçilir.
              Ayrıca simülatörde ARA SIRA (her cold start'ta değil)
              `MissingPluginException` görülüyor (`lineLayer#add` veya
              `fillLayer#add`, `maplibre_gl` platform kanalı) — temel harita
              şekillerini (kara/deniz) ETKİLEMİYOR, annotation/route-çizim
              katmanlarına özgü görünüyor. [2026-08-18] Araştırıldı, kök
              neden HÂLÂ kesinleşmedi ama en olası hipotez: Flutter iOS'un
              "implicit engine" plugin-kayıt callback'i
              (`didInitializeImplicitFlutterEngine`) ile Dart tarafının ilk
              `MapLibreMap` platform-view'ını oluşturması arasında bir yarış
              — `AppDelegate.swift` Flutter'ın KENDİ güncel `flutter create`
              şablonuyla byte-byte aynı (uygulama-seviyesi bir hata değil),
              bu yüzden plugin-kayıt zamanlamasını Flutter'ın önerdiği
              desenden saparak değiştirmenin güvenli bir yolu bulunamadı
              (diğer plugin'leri de etkileyebilirdi). Uygulama kodunda
              düzeltme yapılmadı.
              Ayrıca bu makinede simülatör kendiliğinden "Shutdown" durumuna
              düşüp `flutter run`'ın bağlantısını kesebiliyor (birkaç kez
              gözlendi) — reboot + yeniden `flutter run` ile geçici olarak
              düzeliyor, kalıcı çözüm bulunmadı.
              Ürün adı kesinleşmedi — beta öncesi karara bağlanacak (ADR-0006)
              Ödeme mimarisi 3 sağlayıcıya bölündü: RevenueCat (IAP) +
              iyzico Pazaryeri (marketplace payout) + Paddle (B2B web fatura) —
              hepsi Faz 6/7, şimdi kod yazılmıyor (ADR-0007, ADR-0008)
              infra/supabase/config.toml'daki Postgres major_version=17,
              §3'ün "16" dediğiyle uyuşmuyor — yerel Supabase CLI 16'yı
              reddediyor (bkz. ADR-0002); gerçek uzak proje açılınca eşitle
              Gerçek Sentry DSN ve release imzalama/obfuscate pipeline'ı yok —
              Ç7'nin CI sembol yükleme adımı bilerek yorum satırında, Faz 1'de açılacak
              §3'teki sqlcipher_flutter_libs artık gereksiz — Sprint 1.4'te
              SQLite3MultipleCiphers'a geçildi (bkz. app_database.dart), gerçek
              testle doğrulandı (PRAGMA cipher = chacha20)
              [2026-08-18] connectivity_banner_test.dart'ın Sprint 1.4'ten
              beri açık olan 3-testlik hang'i GERÇEKTEN çözüldü (bkz.
              yukarıdaki SPRINT notunun (b) maddesi) — bu artık bilinen bir
              borç DEĞİL, CI'da bu test dosyası artık güvenilir şekilde ve
              hızlı geçiyor.
              [2026-08-17] Bu makinede `flutter test`/`melos test` (TÜM paket
              için tek seferde) şu anda GÜVENİLİR DEĞİL — frontend_server_aot
              derleyicisi bazen belirleyici biçimde donuyor (CPU zamanı 10+
              dakika ilerlemiyor). 7+ farklı düzeltme denendi (süreç temizliği,
              önbellek silme, Docker'ı durdurma, simülatörü kapatma) hiçbiri
              kalıcı çözmedi — muhtemelen bu makineye özgü bir kaynak/süreç
              sorunu. Tek bir test dosyası çalıştırmak (`flutter test
              path/to/test.dart`) bu sorunu YAŞAMIYOR gibi görünüyor (gerçek
              CI ile karşılaştırma yapılırken doğrulandı) — güvenilmezlik
              tüm-paket toplu çalıştırmaya özgü olabilir.

              [2026-08-17] CI, Sprint 1.1'den beri (yaklaşık 20+ push) HER
              ZAMAN sessizce başarısız oluyordu — hiç fark edilmemişti, gerçek
              `gh run list` ile bu oturumda keşfedildi. Kök nedenler bulunup
              düzeltildi (bkz. commit geçmişi 49b1be9 → 562a9ac):
              1) `dependency_overrides: cli_util` yanlış yöne kilitlenmişti —
                 melos 8.2.2'nin KENDİ workspace-yerel derlemesi (bkz. ADR
                 gerektirmeyen ama gerçek bir keşif: melos, workspace'i
                 tanımak için kendini de yerel olarak derliyor) cli_util
                 0.5.0+ gerektiriyor.
              2) `melos.sdkPath: .fvm/flutter_sdk` sadece yerelde anlamlı —
                 CI'da fvm yok; `MELOS_SDK_PATH: auto` env değişkeni eklendi.
              3) CI'da gerçek Supabase hiç ayağa kaldırılmıyordu — auth/sync
                 testleri gerçek servise ihtiyaç duyuyor; `supabase/setup-cli`
                 + `supabase start` eklendi.
              4) connectivity_banner_test.dart'taki bir test gerçek CI'da
                 sessizce 10 DAKİKA boyunca askıda kalıyordu (üç ayrı gerçek
                 CI çalışmasıyla doğrulandı: 32026227891, sonra aynısı iki kez
                 daha tekrarladı). Kök neden HÂLÂ BULUNAMADI — ama artık
                 `apps/mobile/test/features/sync/presentation/flutter_test_config.dart`
                 (SADECE o dizine özel — paket köküne konursa gerçek ağ
                 isteği yapan testleri kırıyor, bkz. bu dosyanın kendi
                 yorumu) ile 30 saniyeye sınırlandı. Bu bir düzeltme DEĞİL,
                 bir güvenlik ağı — asıl hang hâlâ orada, sadece artık hızlı
                 ve görünür başarısız oluyor. `dart_test.yaml` VE
                 package:test'in `--timeout` CLI bayrağı bu spesifik hang'i
                 ETKİLEMİYOR — flutter test'in AutomatedTestWidgetsFlutterBinding'i
                 kendi ayrı 10dk varsayılan timeout'una sahip, ikisinden de
                 bağımsız.
              5) design_system'ın golden PNG testleri Linux CI'da (macOS'te
                 üretildiler) piksel piksel eşleşmiyor — `@Tags(['golden'])`
                 ile CI'dan hariç tutuldu, ki bu da design_system'ı Test
                 adımında `--ignore=design_system` ile tamamen atlamayı
                 gerektirdi (o paketteki TEK test türü golden).
              CI artık ~7-8 dakikada güvenilir şekilde tamamlanıyor. (O
              zamanki tek KALICI başarısızlık, connectivity_banner_test.dart'ın
              3 testiydi — 2026-08-18'de gerçek kök nedeni bulunup
              düzeltildi, bkz. yukarıdaki SPRINT notu.)

              [2026-08-17] security-auditor, Sprint 1.4 çıktısını inceledi,
              4 bulgu buldu, 3'ü bu PR'da düzeltildi (regresyon testleriyle
              doğrulandı — `flutter test` + `supabase test db`, gerçek yerel
              Supabase'e karşı):
              1) KRİTİK: `route_drafts.sqlite` (ham, budanmamış waypoint
                 enlem/boylamları) şifresizdi — Sprint 1.4 sadece
                 `AppDatabase`'i şifreledi, bu ayrı Drift DB'yi unuttu. Artık
                 aynı SQLite3MultipleCiphers mekanizmasıyla, ama BAĞIMSIZ bir
                 anahtarla şifreli (bkz. database_encryption_key.dart'ın
                 storageKey parametresi).
              2) KRİTİK: `before_route_save` trigger'ı budamayı sadece
                 draft→published GEÇİŞİNDE tetikliyordu — zaten yayınlanmış
                 bir rotaya PostgREST üzerinden budanmamış geom PATCH etmek
                 budamayı atlayıp ev adresini sızdırabiliyordu. Artık
                 `old.geom is distinct from new.geom` da tetikliyor.
              3) YÜKSEK: `grant update on routes` sütun kısıtlaması yoktu —
                 rota sahibi kendi hotness/star_count/comment_count/
                 completion_count'unu doğrudan PATCH ile manipüle edebiliyordu
                 (sahte sosyal kanıt). Sütun-seviyeli GRANT'e geçildi. NOT:
                 ilk denemede id/creator_id grant listesine EKLENMEMİŞTİ —
                 gerçek Supabase'e karşı test edilince PostgREST'in
                 `.upsert()` için ürettiği `ON CONFLICT DO UPDATE`'in payload'daki
                 HER sütunu (id/creator_id dahil, değişmese bile) SET
                 listesine koyduğu ortaya çıktı, bu yüzden ikisi de eklendi
                 (güvenli — id zaten conflict target, creator_id `with check
                 (creator_id = auth.uid())` ile korunuyor). Ders: RLS/GRANT
                 değişikliklerini gerçek `.upsert()` çağrısına karşı test
                 etmeden "sütunu daralttım, güvenli" varsaymak yanlış çıktı.
              4) ORTA, BİLEREK DÜZELTİLMEDİ: `_upsertDraftRoute`'un "her zaman
                 kendi aktif taslağı" varsayımı kodda garanti edilmiyor — OS
                 yedekleme/geri yükleme sonrası draftId çakışması teorik
                 olarak sessiz veri kaybına yol açabilir. Detay ve iki
                 çözüm önerisi docs/backlog.md'de.
              Yeni regresyon testleri: apps/mobile/test/features/sync/data/
              database_encryption_key_test.dart (bağımsız anahtar), ve
              infra/supabase/tests/routes_rls_test.sql (budama bypass +
              hotness manipülasyonu, ikisi de pgTAP ile).
```
*(Her faz geçişinde bu bloğu güncelle.)*
