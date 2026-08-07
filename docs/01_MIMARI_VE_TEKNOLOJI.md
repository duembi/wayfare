# Sistem Mimarisi ve Teknoloji Yığını
## Derinlemesine Teknik Analiz

> Bu doküman `00_YONETICI_OZETI.md`'nin devamıdır. Sorduğun 7 başlığın tamamı,
> trade-off'larıyla. Projeye `Wayfare` kod adıyla hitap ediliyor.

---

# 1. Teknoloji Yığını ve Platform Seçimi

## 1.1 Cross-platform mı Native mi?

Bu soruyu doğru sormanın yolu şu değil: "hangisi daha iyi?" Doğru soru:
**"bu uygulamanın darboğazı nerede?"**

Senin uygulamanın darboğazları:
1. Harita üstünde sürekli yeniden çizilen custom overlay (rota çizgisi, POI pin'leri, konum)
2. Arka planda konum + sensör toplama
3. Liste/feed scroll performansı

| Kriter | Native (Swift + Kotlin) | Flutter | React Native |
|---|---|---|---|
| Geliştirme maliyeti (solo) | **2×** — iki ayrı kod tabanı | 1× | 1.1× (native modül payı) |
| Harita overlay render tutarlılığı | Mükemmel | **Mükemmel** (Impeller, kendi render pipeline'ı) | İyi ama platform view köprüsü jank yaratabilir |
| Animasyon/60-120fps | Mükemmel | **Mükemmel** | İyi (New Architecture ile ciddi düzeldi) |
| Sensör/arka plan konum erişimi | Doğrudan | Plugin + gerekirse platform channel | Plugin + native modül |
| İş piyasası değeri (portfolyo) | Yüksek ama bölünmüş | **Yüksek ve tek** | Yüksek (web geçmişi olana) |
| Ekosistem olgunluğu (harita) | En iyi | İyi (MapLibre/Mapbox resmi SDK) | İyi |
| Öğrenme eğrisi (senin için) | 2 dil + 2 IDE + 2 build sistemi | 1 dil (Dart), C-benzeri, statik tipli | JS/TS — biliyorsan avantaj |
| Binary boyut | En küçük | ~15-20MB baseline | ~20-25MB |
| Web'e uzanma | Yok | Var (Flutter Web — ihtiyatlı) | **Var ve daha iyi** (React Native Web) |

### Kararım: **Flutter 3.44.x / Dart 3.12**

**Neden Flutter:**

- **Render kontrolü.** Flutter kendi rasterizer'ını (artık Impeller, Android'de de
  varsayılan — Skia core'dan çıkarıldı) çalıştırır ve her pikseli kendi çizer. Harita
  üstüne yoğun custom overlay çizen bir app için bu, "platformun ne yapacağını umut
  etmek" ile "ne olacağını bilmek" arasındaki fark demektir.
- **Statik tipli, C-benzeri dil.** Bilgisayar mühendisi olarak Dart'a 3 günde alışırsın.
- **Tek build sistemi, tek debug deneyimi.** Solo geliştirici için tahmin ettiğinden
  daha büyük bir kazanç.

**Neden Native değil:** Solo bir portfolyo/PoC projesinde iki kod tabanını senkron
tutmak, projeyi bitirememenin en garantili yoludur. Native'i, ürün product-market fit
bulup ekip büyüdüğünde, sadece darboğaz olan modül için düşün.

**Neden React Native değil:** Yanlış bir seçim değil — özellikle web hedefin varsa RN
Web, Flutter Web'den daha olgun. Ama senin v1'in mobil-only ve harita ağırlıklı. RN'de
harita bir *native view*'dur ve JS tarafındaki overlay'leri onunla 60fps'te senkronize
etmek klasik bir acı noktasıdır. Flutter'da harita da senin çizdiğin bir surface.

### ⚠️ Flutter 3.44 özel uyarısı

Bu sürümde **Material ve Cupertino, Flutter core'undan çıkarılıp bağımsız paketlere
taşınıyor.** Önümüzdeki aylarda migration gerektirecek bir değişiklik. Pratik sonucu:

- `pubspec.yaml`'da **kesin sürüm pinle**, caret (`^`) kullanma. FVM kullan.
- Design system'ini Material widget'larına doğrudan bağlama — kendi `WfButton`,
  `WfCard` sarmalayıcılarını yaz. Material paketi değişirse tek yerden düzeltirsin.

## 1.2 Web'i de kapsayan entegre yapı

v1'de web yok ama mimariyi bugün web'i **öldürmeyecek** şekilde kurmalısın.

| Yaklaşım | Nasıl | Artı | Eksi |
|---|---|---|---|
| **A. Flutter Web** | Aynı kod tabanı `-d chrome` | Sıfır ek iş | SEO felaket (CanvasKit DOM üretmez), ilk yükleme 2-4MB |
| **B. Ayrı Next.js web** | Paylaşılan: sadece API + tip şeması | SEO mükemmel, web-native UX | İki kod tabanı |
| **C. Hibrit (önerilen)** | Next.js = public keşif/SEO; Flutter Web = giriş yapılmış panel | SEO + kod paylaşımı | Orta karmaşıklık |

### Kararım: **C — ama Faz 7'de.**

Senin uygulamanda web'in birincil işi **keşif ve SEO** olacak: "Barselona kültür rotası"
araması Google'da senin sayfana düşmeli. Bu, Flutter Web'in yapısal olarak
**yapamayacağı** bir şeydir.

**Bugün yapman gereken tek hazırlık:** İş mantığını `packages/core` içindeki **saf Dart**
paketlerine koy. Domain modelleri, validasyon, mesafe/süre hesabı, ranking formülü —
hiçbiri `flutter` import etmemeli. Böylece hem test edilebilir olurlar hem de yarın
taşınırlar.

```
packages/core/          → saf Dart. `flutter` import'u YASAK (analysis_options ile zorla)
packages/design_system/ → Flutter'a bağımlı, platform-agnostik widget'lar
apps/mobile/            → Flutter mobil
apps/web/               → (Faz 7) Next.js
```

---

# 2. Sistem Mimarisi ve Backend

## 2.1 Veritabanı seçimi: neden tartışma bile yok

Senin uygulamanın **birinci sınıf veri tipi bir çizgidir** (LineString). Yaptığın her
sorgu coğrafi:

- "Bana 5 km yakınımdaki kültür rotalarını getir"
- "Bu rotanın uzunluğu kaç metre?"
- "Bu rotanın 200 m yakınındaki restoranlar hangileri?"
- "Bu iki rota %70 örtüşüyor mu?" (duplicate tespiti)

| DB | Coğrafi yetenek | Verdict |
|---|---|---|
| **PostgreSQL + PostGIS** | Endüstri standardı. `ST_DWithin`, `ST_Length`, `ST_Simplify`, `ST_Intersects`, GIST indeks, KNN operatörü | ✅ **Seçim** |
| Firebase Firestore | Yok. Geohash prefix hack'i gerekir. LineString diye bir şey yok. Rota geometrisini JSON blob olarak tutup client'ta filtrelemek zorunda kalırsın | ❌ Eleme sebebi |
| MongoDB | `2dsphere` var, `$near`/`$geoIntersects` çalışır. Ama LineString üzerinde uzunluk/basitleştirme/segment işlemleri yok | ⚠️ Yetersiz |
| MySQL 8 spatial | Var ama PostGIS'in yanında oyuncak | ❌ |

**PostGIS başka hiçbir şeyin sana veremeyeceğini veriyor.** Bu tek başına backend
kararını da belirliyor.

### Şema tasarımı (kritik kısımlar)

```sql
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS vector;      -- öneri motoru (Faz 5)
CREATE EXTENSION IF NOT EXISTS pg_trgm;     -- başlık araması

CREATE TYPE travel_mode AS ENUM ('walk','bike','scooter','car','transit');
CREATE TYPE route_category AS ENUM ('nature','culture','fashion','art','food','history','nightlife');

CREATE TABLE routes (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  creator_id      uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  title           text NOT NULL CHECK (length(title) BETWEEN 3 AND 120),
  description     text,
  categories      route_category[] NOT NULL DEFAULT '{}',
  mode            travel_mode NOT NULL,

  -- GEOMETRİ: iki ayrı sütun. Sebebi aşağıda.
  geom            geography(LineStringZ, 4326) NOT NULL,   -- tam çözünürlük + yükseklik
  geom_preview    geography(LineString,  4326) NOT NULL,   -- ST_Simplify'lı, liste için

  -- TÜRETİLMİŞ SÜTUNLAR: uygulamada değil, DB'de hesaplansın
  start_point     geography(Point,4326)
                  GENERATED ALWAYS AS (ST_StartPoint(geom::geometry)::geography) STORED,
  bbox            geometry(Polygon,4326)
                  GENERATED ALWAYS AS (ST_Envelope(geom::geometry)) STORED,
  length_m        double precision
                  GENERATED ALWAYS AS (ST_Length(geom)) STORED,

  elevation_gain_m  double precision,
  est_duration_s    integer,

  -- DENORMALİZE SAYAÇLAR: trigger ile bakımı yapılır, COUNT(*) ASLA
  star_count       integer NOT NULL DEFAULT 0,
  comment_count    integer NOT NULL DEFAULT 0,
  completion_count integer NOT NULL DEFAULT 0,

  hotness         double precision NOT NULL DEFAULT 0,   -- sıralama skoru, §2.2
  source          text NOT NULL DEFAULT 'user',          -- 'user' | 'ai' | 'import'
  status          text NOT NULL DEFAULT 'draft',         -- draft|published|flagged|removed
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);

-- İNDEKSLER — bunlar olmadan 10k satırda bile sequential scan yersin
CREATE INDEX routes_start_gix   ON routes USING GIST (start_point);
CREATE INDEX routes_bbox_gix    ON routes USING GIST (bbox);
CREATE INDEX routes_geom_gix    ON routes USING GIST (geom);
CREATE INDEX routes_hotness_idx ON routes (hotness DESC) WHERE status = 'published';
CREATE INDEX routes_cat_gin     ON routes USING GIN (categories);
CREATE INDEX routes_creator_idx ON routes (creator_id, created_at DESC);
```

**Neden iki geometri sütunu?** Keşif listesinde 50 rota gösteriyorsun. Her biri 800 nokta
içeren tam geometriyle gelirse cevap 4 MB olur ve mobil bağlantıda 6 saniye sürer.
`ST_Simplify(geom, 0.0001)` ile 40 noktaya inersin, cevap 60 KB olur. **Tam geometriyi
sadece detay ekranında iste.** Bu, mobil harita uygulamalarında en sık yapılan
performans hatasıdır.

**Neden `geography` ve `geometry` karışık?** `geography` küresel hesap yapar (metre
cinsinden doğru mesafe, dünya çapında). `geometry` düzlemsel, daha hızlı ve bazı
fonksiyonlar sadece onda var. Kural: **mesafe/uzunluk → `geography`,
topoloji/kesişim/bbox → `geometry`**. Cast maliyeti ihmal edilebilir.

**Neden `ST_DWithin`, `ST_Distance < x` değil?** `ST_DWithin` GIST indeksini kullanır,
`ST_Distance` kullanmaz. İkincisi tabloyu baştan sona tarar. Bu tek satır, 100k rotada
800 ms ile 4 ms arasındaki fark demektir.

### Keşif sorgusu (kalp sorgu)

```sql
SELECT id, title, categories, mode, length_m, est_duration_s, star_count,
       ST_AsGeoJSON(geom_preview) AS preview
FROM routes
WHERE status = 'published'
  AND mode = $1
  AND categories && $2::route_category[]           -- dizi kesişimi, GIN indeks
  AND ST_DWithin(start_point, $3::geography, $4)   -- GIST indeks
ORDER BY hotness DESC
LIMIT 20 OFFSET $5;
```

`EXPLAIN ANALYZE` ile doğrula. `Seq Scan` görürsen indeks kullanılmıyor demektir.

## 2.2 Sıralama algoritması — "yıldız alan üstte çıksın" tuzağı

Dokümanında "yıldız alan rotalar daha üstte çıkacak" yazıyor. Naif uygularsan
(`ORDER BY star_count DESC`) üç şey olur:

1. **Zengin daha zengin olur.** İlk gün 5 yıldız alan rota sonsuza kadar tepede kalır,
   yeni rotalar hiç görünmez, yeni kullanıcı içerik üretmeyi bırakır.
2. **Bayatlar.** 2 yıl önceki rota, bugün yapılmış daha iyi rotayı gömer.
3. **2 yıldızlı-2 oylu rota, 40 yıldızlı-50 oylu rotayı yener** (oran vs. mutlak sayı).

**Doğru yaklaşım — iki bileşenli skor:**

```
hotness = wilson_lower_bound(star_count, view_count) × time_decay(age_hours)

wilson_lower_bound(p, n)        -- %95 güven alt sınırı; az oylu içeriği cezalandırır
time_decay(t) = 1 / (t + 2)^1.5 -- Hacker News gravity
```

Bunu `pg_cron` ile saatte bir toplu güncelle (her yıldızda değil — yazma amplifikasyonu
yaratır). PostgreSQL fonksiyonu olarak yaz, uygulama katmanında değil.

Ayrıca **kişiselleştirme sinyali** ekle:

```
final = 0.5 × hotness + 0.3 × proximity_score + 0.2 × affinity_score
```

Ağırlıkları config'ten okunabilir yap — A/B testi yapacaksın.

## 2.3 Backend: Docker mı, kendi sunucun mu, BaaS mı?

Bu üç seçenek değil, bir spektrum. Senin için doğru cevap **hibrit**.

| Seçenek | Ne alırsın | Ne kaybedersin | PoC uygunluğu |
|---|---|---|---|
| **Saf BaaS (Firebase)** | Hız | PostGIS. Vendor lock-in. Sorgu esnekliği | ❌ Geo yok |
| **Saf BaaS (Supabase)** | Hız + Postgres + PostGIS + RLS + Auth + Storage + Realtime | Ağır/uzun işlemler (Edge Function limiti). Cold start | ✅ %80'i |
| **Kendi sunucun (VPS + Docker)** | Tam kontrol | Auth, RLS, storage, realtime, backup, TLS, monitoring — hepsini sen yazacaksın. **Aylarca** | ❌ PoC'yi öldürür |
| **Hibrit** | Supabase + tek Dockerize servis | Biraz operasyon | ✅ **Seçim** |

### Kararım: **Supabase + tek Dockerize FastAPI servisi**

```
┌──────────────────────────────────────────────────────────┐
│                    Flutter (iOS/Android)                  │
└────────────┬──────────────────────────┬──────────────────┘
             │ supabase-flutter SDK      │ HTTPS + Supabase JWT
             │ (auth, CRUD, realtime,    │
             │  storage) — RLS korumalı  │
             ▼                           ▼
┌────────────────────────┐   ┌──────────────────────────────┐
│      SUPABASE          │   │  wayfare-api (Docker/FastAPI)│
│ ─────────────────────  │   │ ──────────────────────────── │
│ • Auth (JWT, OAuth)    │◄──┤ • Rota planlama (Valhalla    │
│ • Postgres + PostGIS   │   │   proxy + costing mapping)   │
│ • Row Level Security   │   │ • AI rota üretim pipeline'ı  │
│ • Storage (foto/video) │   │ • Öneri motoru (pgvector)    │
│ • Realtime             │   │ • Anti-fraud doğrulama       │
│ • Edge Fn (hafif iş)   │   │ • (Faz 6) Ödeme webhook'ları │
└────────────────────────┘   └───────────┬──────────────────┘
                                          │
                              ┌───────────▼──────────────┐
                              │  valhalla (Docker)       │
                              │  OSM extract + tiles     │
                              └──────────────────────────┘
```

**Neden ikiye bölüyorum:** Supabase Edge Functions Deno üzerinde çalışır, cold start'ı
var, uzun süren işlemler için tasarlanmamış ve ağır bağımlılık (routing kütüphaneleri,
ML) yükleyemezsin. Rota üretimi 30 saniye sürebilir. Bunu bir container'a koy.

**Neden ikiden fazlaya bölmüyorum:** Mikroservis, solo geliştirici için negatif değerdir.
Dağıtık sistem debug etmek, tek servisi debug etmekten 5× zordur. **Modüler monolit**
yaz: içeride net modül sınırları olan tek servis.

### Docker: evet — ama doğru sebeple

**Kullan:**
- ✅ **Lokal geliştirme** — `docker compose up` ile Postgres+PostGIS+Valhalla+API.
  "Bende çalışıyordu" problemini bitirir. Bu tek başına Docker'ı hak ettirir.
- ✅ **Valhalla** — kaynaktan derlemek işkence, resmi image var
- ✅ **Deployment** — Fly.io / Cloud Run / Railway container alır

**Kullanma:**
- ❌ Flutter build'i için (FVM yeterli)
- ❌ Kubernetes (PoC'de kesinlikle hayır — sıfıra ölçeklenen bir PaaS yeter)

```yaml
# docker-compose.yml — lokal geliştirme
services:
  db:
    image: postgis/postgis:16-3.4
    environment: { POSTGRES_PASSWORD: dev, POSTGRES_DB: wayfare }
    ports: ["5432:5432"]
    volumes: ["./infra/db/init:/docker-entrypoint-initdb.d", "pgdata:/var/lib/postgresql/data"]
  valhalla:
    image: ghcr.io/gis-ops/docker-valhalla/valhalla:latest
    ports: ["8002:8002"]
    volumes: ["./infra/valhalla:/custom_files"]
    environment: { tile_urls: "https://download.geofabrik.de/europe/turkey-latest.osm.pbf" }
  api:
    build: ./services/api
    ports: ["8000:8000"]
    depends_on: [db, valhalla]
    environment:
      DATABASE_URL: postgresql://postgres:dev@db:5432/wayfare
      VALHALLA_URL: http://valhalla:8002
volumes: { pgdata: }
```

**Not:** Türkiye extract'i ~500 MB, tile build'i ilk seferde ~20 dakika ve ~4 GB disk.
Global istiyorsan bu 100+ GB'a çıkar — o yüzden PoC'de tek ülke/tek şehirle başla.

---

# 3. Versiyon Kontrol ve Geliştirme Süreçleri

## 3.1 Branching modeli

| Model | Kime uygun | Sana uygun mu |
|---|---|---|
| **GitFlow** (develop/release/hotfix) | Sürümlü, planlı release yapan büyük ekipler | ❌ Solo'da saf tören |
| **GitHub Flow** | Web, sürekli deploy | ⚠️ Yakın ama mobilde "deploy" store onayı demek |
| **Trunk-based + kısa ömürlü branch** | Küçük ekip, hızlı iterasyon | ✅ **Seçim** |

```
main ─────●────●─────●──────●────●───────●─────►  her zaman yeşil, release'e hazır
           \    \                \
            ●    ●                ●   feat/* — max 2-3 gün, sonra squash-merge
```

**Kurallar:**

1. `main` korumalı. Solo bile olsan branch protection aç: PR zorunlu + CI yeşil zorunlu.
   **Neden solo'da?** Çünkü PR ekranı seni kendi diff'ini okumaya zorlar. Doğrudan push
   edenlerin bulduğu bug sayısı, PR açanların yarısı kadar.
2. Branch ömrü **72 saat**. Uzuyorsa özellik çok büyük, böl.
3. **Squash merge.** Tarihçe okunabilir kalır.
4. Uzun ömürlü branch yerine **feature flag**. Yarım özelliği `main`'e kapalı flag
   arkasında merge et.

**Branch isimlendirme:**
```
feat/WF-12-route-drawing
fix/WF-31-ios-background-location-crash
chore/WF-40-bump-flutter-3.44.7
spike/valhalla-costing-experiment      ← her zaman silinir, asla merge edilmez
```

**Conventional Commits** — CHANGELOG ve semver'i otomatikleştirir:
```
feat(routes): add polyline simplification on save
fix(nav): prevent map rebuild on location tick
perf(feed): use geom_preview instead of full geometry
BREAKING CHANGE: routes.geom now LineStringZ
```

## 3.2 Sürümleme ve release

- `pubspec.yaml`: `version: 1.4.2+37` → `1.4.2` = semver, `37` = build number.
  **Build number CI'da otomatik artmalı** (`github.run_number`), elle asla.
- Tag: `v1.4.2`
- Kanallar: `internal` (her main merge) → `beta` (TestFlight / Play Internal) → `production`
- Store submission'ı ilk seferde 2-4 tur sürer. Buna **3 hafta** ayır.

## 3.3 CI/CD

```yaml
# .github/workflows/ci.yml
name: CI
on: { pull_request: { branches: [main] }, push: { branches: [main] } }
jobs:
  quality:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with: { flutter-version: '3.44.7', channel: stable, cache: true }
      - run: dart pub global activate melos && melos bootstrap
      - run: melos run format:check
      - run: melos run analyze          # flutter analyze --fatal-infos
      - run: melos run test:coverage
  build-android:
    needs: quality
    runs-on: ubuntu-latest
    # ... flutter build appbundle --obfuscate --split-debug-info=build/symbols
  build-ios:
    needs: quality
    runs-on: macos-latest
    # ... flutter build ipa --obfuscate --split-debug-info=build/symbols
```

> **Ücret notu:** macOS runner'ları GitHub Actions'ta 10× dakika maliyetli. Public
> repo'da ücretsiz. Private ise iOS build'i sadece `main` merge'lerinde çalıştır.
> Alternatif: **Codemagic** (Flutter'a özel, cömert ücretsiz katman).

## 3.4 Açık kaynak entegre mi etmeli, custom mu yazmalı?

Her bağımlılık için sırayla sor:

**Adım 1 — Bu senin farklılaştırıcın mı?**
> Rota ranking algoritman, rota çizim UX'in, AI rota üretim pipeline'ın →
> **kendin yaz.** Bunlar ürünün. Dışarıdan alırsan ürünün yok demektir.

**Adım 2 — Bu çözülmüş bir emtia mı?**
> HTTP client, JSON serialization, tarih formatlama, resim önbelleği, permission
> handling → **al.** Bunları yazmak sıfır değer üretir, yalnızca bug üretir.

**Adım 3 — Sağlık kontrolü (hepsi geçmeli):**

| Kontrol | Eşik | Neden |
|---|---|---|
| Son commit | < 6 ay | Terk edilmiş paket = teknik borç bombası |
| Yıldız **veya** kurumsal destek | >1000 ⭐ ya da bilinen sponsor | Bus factor |
| Açık / kapalı issue oranı | < 0.3 | Bakımcı gerçekten bakıyor mu |
| Lisans | MIT / BSD / Apache-2.0 | **AGPL/GPL'den kaçın** — kapalı kaynak store app'i |
| Bağımlılık ağacı | Sığ | Her transitive bağımlılık senin risk yüzeyin |
| Platform desteği | iOS + Android ikisi de | Yarısı çalışan plugin = platform channel yazma işi |

> **Gerçek örnek — bu tam olarak başına gelirdi:** Flutter topluluğu iki kez "en hızlı"
> lokal veritabanına yatırım yaptı (**Hive**, sonra **Isar**) ve iki kez de orijinal
> geliştirici projeyi bıraktı. Bugün ikisi de bakımsız. 2024'te Isar seçen ekipler
> 2026'da özellik değil **migration kodu** yazıyor. Bu yüzden Drift öneriyorum: en hızlı
> değil, ama **bakılan**. Bakım bir özelliktir — hem de en önemlisi.

**Adım 4 — Her zaman sarmala (Ports & Adapters):**

```dart
// packages/core/lib/ports/routing_port.dart   ← senin arayüzün, saf Dart
abstract interface class RoutingPort {
  Future<Result<RoutePlan, RoutingFailure>> plan({
    required List<LatLng> waypoints,
    required TravelMode mode,
    RoutePreferences? prefs,
  });
}

// packages/adapters/lib/valhalla_routing_adapter.dart  ← değiştirilebilir
final class ValhallaRoutingAdapter implements RoutingPort { ... }
```

Valhalla'dan GraphHopper'a geçmek **tek dosya** değiştirmek olur, 40 çağrı yerini bulmak
değil. Bu kuralı üç yerde mutlaka uygula: **harita SDK'sı, rota motoru, ödeme sağlayıcısı.**

---

# 4. UI/UX Tasarımı ve Performans

## 4.1 "Çok sade ve kullanımı kolay" — bunu nasıl gerçekten yaparsın

Dokümanında "uygulama çok sade olacak" yazıyor, hemen üstünde 22 özellik var. Bu
çelişkiyi çözmenin yolu özellik silmek değil, **hiyerarşi kurmak.**

**Prensip 1 — Tek birincil eylem.** Her ekranda görsel olarak baskın tek bir buton olsun.
Ana ekranda bu "Rota Bul"dur. "Rota Oluştur" ikincildir (FAB). Diğer her şey üçüncüldür.

**Prensip 2 — Aşamalı açığa çıkarma.** Filtrelerin bir matris: 7 kategori × 5 mod = 35
kombinasyon. Hepsini aynı anda gösterme:
```
Adım 1: "Nasıl gezmek istersin?"   → 5 büyük ikon (yürü/bisiklet/scooter/araba/toplu taşıma)
Adım 2: "Ne arıyorsun?"            → 7 kategori çipi, çoklu seçim
Adım 3: Sonuçlar                    → filtreler artık üstte küçük çipler halinde
```
Bu üç ekran, tek karmaşık ekrandan **hızlıdır** — her adımda tek karar var. Hick yasası.

**Prensip 3 — Harita birinci sınıf vatandaş.** Kullanıcının %80'i haritayla etkileşir.
Harita ekranın en az %60'ını kaplamalı, alt sheet ile içerik gelmeli.

**Prensip 4 — Boş durum tasarımı.** Soğuk başlangıçta çoğu kullanıcı boş ekran görecek.
"Sonuç bulunamadı" yazma; "Bu bölgede henüz rota yok — ilk sen oluştur" + doğrudan eylem
butonu koy.

**Prensip 5 — Platform kurallarına uy, savaşma.** iOS'ta swipe back, Android'de geri
tuşu ve predictive back çalışmalı. Flutter'da bu bedava değil, `PopScope` gerekir.

**Prensip 6 — Erişilebilirlik ölçülebilir bir gerekliliktir.**
- Minimum dokunma hedefi: **48×48 dp** (Android) / **44×44 pt** (iOS)
- Kontrast oranı ≥ 4.5:1 (normal metin)
- Her ikon butonuna `Semantics(label: ...)`
- `MediaQuery.textScalerOf(context)` — kullanıcı fontu %200 yaparsa layout bozulmamalı

**Prensip 7 — Optimistic UI.** Kullanıcı yıldıza bastığında sunucuyu bekleme; anında
doldur, arka planda gönder, hata olursa geri al.

**Prensip 8 — 200 ms kuralı.** 100 ms altı = anlık. 100-300 ms = akıcı.
>1 s = kullanıcı bağlamı kaybeder, skeleton göster.

### Responsive ölçekleme — `flutter_screenutil`

Farklı ekran boyutları (küçük telefon → büyük telefon → tablet) arasında tutarlı görünüm
için `flutter_screenutil` kullanılıyor (bkz. ADR-0007). İki uyarı:

**1. Sağlık kontrolü sınırda.** Paketin son yayını 2 yıl önce (05.2024), yayıncı
doğrulanmamış. `CLAUDE.md`'nin kendi "<6 ay" kriterini geçmiyor. Ama Isar/Hive'daki gibi
kritik değil çünkü UI katmanında izole — bir gün terk edilirse `design_system`
sarmalayıcılarının arkasında tek noktadan değiştirilir, veri migrasyonu gerektirmez.
**Bu nedenle: `.w`/`.h`/`.sp`/`.r` uzantılarını doğrudan `features/` içinde kullanma,
sadece `packages/design_system` widget'larının implementasyonunda kullan.**

**2. Erişilebilirlik çatışması — Prensip 6 ile doğrudan ilgili.** Paketin dokümantasyonu
`textScaleFactor`'ı sabitleyerek sistem font büyütmesini "sorunu çözmek" için kapatmayı
öneriyor. **Bunu asla yapma.** `minTextAdapt: true` ile başla, `.sp`'yi sadece *tasarım
ölçeği* için kullan; kullanıcının sistem erişilebilirlik ayarı (%200 font) her zaman
kazanmalı. Bu ikisi çakıştığında proje kuralı (erişilebilirlik) kazanır, paketin
"varsayılan" önerisi değil.

## 4.2 State Management

### Riverpod 3.x — neden

Riverpod 3.0'ın getirdiği ve **senin uygulamana birebir uyan** dört şey:

1. **Entegre offline persistence (stale-while-revalidate).** Turist yurtdışında, roaming
   kapalı. Uygulamayı açtığında son gördüğü rotalar anında gelir, ağ dönerse tazelenir.
   Bunu elle yazmak haftalar alır.
2. **Otomatik retry (exponential backoff).** Mobil ağ titrek.
3. **Mutations API.** Yazma işlemlerinin ara durumları birinci sınıf.
4. **Birleşik `Ref` tipleri.** Provider imzaları sadeleşti.

| | Riverpod 3 | BLoC | GetX |
|---|---|---|---|
| Derleme zamanı güvenlik | ✅ | ✅ | ❌ |
| BuildContext'siz test | ✅ | ✅ | ⚠️ |
| Boilerplate | Düşük (codegen) | Yüksek | Çok düşük |
| Karmaşık durum makinesi | Orta | ✅ Mükemmel | ❌ |
| Offline/cache | ✅ Dahili | Elle | Elle |
| Ekosistem 2026 | De facto standart | Güçlü, kurumsal | Azalıyor, anti-pattern teşvik ediyor |

### Kararım: **Riverpod 3.x global + navigasyon için elle yazılmış sealed durum makinesi**

Navigasyon, hiçbir state kütüphanesinin doğru modellemediği bir şeydir: gerçek bir sonlu
durum makinesi. Onu açıkça yaz:

```dart
sealed class NavState { const NavState(); }
final class NavIdle      extends NavState { const NavIdle(); }
final class NavPlanning  extends NavState { const NavPlanning(); }
final class NavActive    extends NavState {
  final RoutePlan plan;
  final int currentManeuverIndex;
  final double distanceToNextManeuverM;
  const NavActive(this.plan, this.currentManeuverIndex, this.distanceToNextManeuverM);
}
final class NavRerouting extends NavState { final RoutePlan stale; const NavRerouting(this.stale); }
final class NavOffRoute  extends NavState { final Duration since; const NavOffRoute(this.since); }
final class NavArrived   extends NavState { final RouteSummary summary; const NavArrived(this.summary); }

// Geçişler tek yerde, exhaustive switch ile — derleyici eksik case'i yakalar
NavState reduce(NavState s, NavEvent e) => switch ((s, e)) {
  (NavIdle _,     StartNav ev)          => const NavPlanning(),
  (NavActive a,   LocationTick ev)      => _advance(a, ev),
  (NavActive a,   DeviatedFromPath _)   => NavOffRoute(Duration.zero),
  (NavOffRoute o, DeviationPersisted _) => NavRerouting(/*...*/),
  _ => s,
};
```

Dart 3'ün pattern matching'inin parladığı yer. `sealed` sayesinde yeni durum eklediğinde
derleyici **her switch'te** eksik case'i gösterir. Navigasyon gibi hata affetmeyen bir
alanda paha biçilmez.

## 4.3 Rendering optimizasyonu — harita uygulamasına özel

### ⚠️ En büyük tuzak: harita widget'ının yeniden inşası

Harita uygulamalarında **1 numaralı performans hatası.** Konum her saniye güncelleniyor.
Harita widget'ı konum provider'ını `watch` ediyorsa, saniyede bir tüm harita ağacı
yeniden inşa edilir → jank, pil tükenmesi, kamera sıçraması.

```dart
// ❌ YANLIŞ — konum her değiştiğinde harita rebuild olur
class MapScreen extends ConsumerWidget {
  Widget build(context, ref) {
    final loc = ref.watch(locationProvider);   // ← katil satır
    return MapLibreMap(myLocation: loc, ...);
  }
}

// ✅ DOĞRU — harita bir kez inşa edilir, imperatif olarak güncellenir
class MapScreen extends ConsumerStatefulWidget { ... }

class _MapScreenState extends ConsumerState<MapScreen> {
  MapLibreMapController? _c;

  @override
  Widget build(BuildContext context) {
    // listen: build'i tetiklemez, yan etki çalıştırır
    ref.listen<LatLng?>(locationProvider, (prev, next) {
      if (next != null) _c?.updateMyLocation(next);   // imperatif
    });

    return RepaintBoundary(                    // raster katmanını izole et
      child: MapLibreMap(
        onMapCreated: (c) => _c = c,
        styleString: _style,                   // sabit — değişirse harita sıfırlanır
      ),
    );
  }
}
```

**Kural:** Harita bir *imperatif* nesnedir, deklaratif ağacın içinde yaşar ama onunla
birlikte yeniden yaratılmamalıdır.

### Diğer optimizasyonlar

| Teknik | Ne yapar | Nasıl |
|---|---|---|
| `const` constructor | Widget'ı yeniden inşa etmez | Her sabit widget'a. Lint ile zorla |
| `RepaintBoundary` | Ayrı raster katmanı | Harita, animasyonlu bileşen, sürekli değişen sayaç etrafına |
| `ref.watch(p.select(...))` | Sadece o alan değişince rebuild | Büyük state nesnelerinde **her zaman** |
| `ListView.builder` + `itemExtent` | Lazy + düzen hesabı atlanır | Feed'de. `cacheExtent: 500` |
| `AutomaticKeepAlive` kapat | Off-screen widget'lar bellekte kalmaz | `addAutomaticKeepAlives: false` |
| `Isolate` / `compute` | Ağır hesap UI thread'i bloklamaz | Polyline simplification, sensör füzyonu, GPX parse |
| Vektör tile | Raster'a göre 10× az bant genişliği | MapLibre zaten vektör |
| `cached_network_image` | Disk + bellek önbelleği | **Asla tam çözünürlük yükleme** |
| Deferred loading | Başlangıç binary'sini küçültür | Nadir özellikler (`deferred as`) |

### Performans bütçesi — ölç, tahmin etme

| Metrik | Hedef | Nasıl ölçülür |
|---|---|---|
| Soğuk başlangıç → ilk etkileşilebilir kare | < 2000 ms | `flutter run --profile --trace-startup` |
| Kare bütçesi | < 16.6 ms (120Hz'de 8.3 ms) | DevTools, **UI ve raster thread ayrı ayrı** |
| Harita pan/zoom | Düşen kare yok | DevTools timeline, gerçek cihazda |
| Feed scroll | Düşen kare yok | Aynı |
| Crash-free oturum | > %99.5 | Sentry |
| APK/IPA boyutu | < 40 MB | `flutter build --analyze-size` |

> **Kritik:** Performansı **asla debug modda ölçme.** Debug build 5-10× yavaştır ve
> tamamen yanıltıcıdır. Her zaman `--profile` ve **gerçek cihaz** (simülatör de yalan söyler).
>
> **UI thread vs raster thread:** UI thread yavaşsa senin Dart kodun ağır. Raster thread
> yavaşsa çizim ağır (çok katman, saydamlık, gölge, clip). Çözümleri tamamen farklı —
> hangisi olduğunu bilmeden optimize etme.

---

# 5. Entegrasyonlar ve Sensör Yönetimi

## 5.1 Ödeme sistemleri

### 🚨 Önce hukuk, sonra kod — ve önce coğrafya

Dokümanında şu var: *"bakiye uygulama içerisindeki cüzdanda tutulacak, yalnızca uygulama
üzerinden harcama yapılabilecek."*

Bunun teknik adı **saklı değerli hesap (stored value account)** ve Türkiye'de bu,
**6493 sayılı Ödeme ve Menkul Kıymet Mutabakat Sistemleri, Ödeme Hizmetleri ve
Elektronik Para Kuruluşları Hakkında Kanun** kapsamına girebilir. Kullanıcı adına para
tutmak, düzenlemeye tabi bir faaliyettir. AB'de karşılığı PSD2/EMD2'dir.

Ben avukat değilim ve bu hukuki tavsiye değil — ama mimari tavsiyem net:

> **PoC fazında gerçek para tutma. Nokta.**

**⚠️ Coğrafi kısıt (ADR-0007):** Bu dokümanın önceki sürümü "Stripe Connect Express"
öneriyordu. Bu **çalışmaz** — Stripe'ın desteklediği ülke listesinde Türkiye yok, Türkiye
merkezli bir işletme Stripe hesabı açamaz. Bu yüzden ödeme mimarisi **iki ayrı akışa**
bölünüyor; ikisi de farklı sağlayıcı kullanıyor:

| Akış | Yön | Sağlayıcı | Ne zaman |
|---|---|---|---|
| **A. Uygulama içi satın alma** | Kullanıcı → uygulama (premium, reklamsız vs. — v1'de yok) | **RevenueCat** (`purchases_flutter`) — StoreKit/Play Billing sarmalayıcı | İleride, varsa |
| **B. Marketplace payout** | Platform → rota çizen / işletme reklamı tahsilatı | **iyzico Pazaryeri** (Alt Üye İşyeri API) | Faz 6 |

**A ve B'yi karıştırma — bu en sık yapılan mimari hata olur.** RevenueCat parayı Apple/
Google topluyor ve sana aktarıyor; rota çizene ödeme yapamaz, bunun için tasarlanmamış.
Türkiye'de IAP zaten çalışır çünkü Apple ve Google TL'yi kendi sistemlerinde işliyor —
Stripe'ın olmaması bunu etkilemez. Ama **çok taraflı** para akışı (platform → üçüncü
taraf) için ayrı bir marketplace/split-payment altyapısı şart.

**B için Türkiye'deki gerçek seçenekler — split payment (bölünmüş ödeme) destekleyenler:**

| Sağlayıcı | Ürün | Nasıl çalışıyor | Not |
|---|---|---|---|
| **iyzico** (önerilen) | Pazaryeri — Alt Üye İşyeri API | Son kullanıcı öder → para iyzico'ya gelir → iyzico platform komisyonunu ayırıp kalanı `subMerchantKey` ile tanımlı alt üyeye (rota çizen) otomatik aktarır | **Bireysel** alt üye tipini destekliyor — rota çizen kullanıcıların çoğu şirket değil birey olacak, bu kritik |
| **PayTR** | Pazaryeri Çözümü | Benzer alt üye + otomatik hakediş/komisyon hesaplama, hızlı iframe checkout | Multi-tenant/SaaS senaryoları için esnek; iyi bir yedek |

**iyzico ve PayTR'ın resmi Flutter SDK'sı yok** — ikisi de REST API. `PaymentPort`
arayüzünün arkasında `dio` ile doğrudan entegre edilecek (bkz. §3.4 Ports & Adapters).
Bu aslında avantaj: SDK bağımlılığı olmadığı için sağlayıcı değişimi tek dosyada kalır.

**A için — RevenueCat kullanımı:**

```dart
// packages/core/lib/ports/purchase_port.dart — saf Dart arayüz
abstract interface class PurchasePort {
  Future<Result<Offering, PurchaseFailure>> getOfferings();
  Future<Result<void, PurchaseFailure>> purchase(Package package);
  Stream<CustomerInfo> customerInfoStream();
}

// packages/adapters/lib/revenuecat_purchase_adapter.dart
final class RevenueCatPurchaseAdapter implements PurchasePort { ... }
```

RevenueCat'in kendisi ödeme almaz — Apple StoreKit ve Google Play Billing'i sarmalar,
receipt doğrulama + entitlement yönetimini kolaylaştırır. Web aboneliği için Stripe/Paddle
entegrasyonu sunuyor ama bu, mobil-only v1'de kullanılmayacak.

### C. Üçüncü akış — işletme paneli faturalandırması (Faz 6/7, WEB — bkz. ADR-0008)

A ve B'ye ek olarak, dokümanındaki "işletmelerle iş birliği/reklam alınacak" maddesinin
**tahsilat** tarafı için üçüncü bir akış var: işletmenin platforma reklam ücreti ödemesi.
Bu, B'deki marketplace payout'la (platform → rota çizen) **karıştırılmamalı** — burada
platform kendi ürününü (reklam yeri) doğrudan satıyor, klasik SaaS/Merchant of Record
satışı. Bunun için **Paddle** seçildi:

- Paddle, Merchant of Record modeliyle vergi/KDV uyumu, chargeback ve uyumluluğu
  kendi üzerine alıyor
- **Türkiye'yi satıcı ülke olarak destekliyor** — Stripe'ın bıraktığı boşluğu tam
  burada dolduruyor
- Sadece `apps/web` (Faz 7) kapsamında; mobil uygulamaya hiç girmiyor, App Store/Play
  Store IAP kurallarıyla hiç kesişmiyor çünkü tüketici değil işletme müşterisi

**Paddle'ı A veya B akışında kullanma.** Marketplace/payout için Paddle'ın kendi
dokümantasyonu "yanlış araç" diyor; mobil IAP'te Türkiye App Store red riski taşıyor
(sadece ABD/AB'de belirli koşullarla dış ödemeye izin var). Ayrıntı ADR-0008'de.

### Cüzdanı bir gün yazarsan: çift girişli defter

`users.balance` diye bir sütun **asla** yapma.

```sql
-- ❌ ASLA: UPDATE users SET balance = balance - 50 WHERE id = ...
--    Race condition, denetlenemez, mutabakat imkânsız, hata düzeltilemez.

CREATE TABLE ledger_accounts (
  id       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid REFERENCES profiles(id),
  kind     text NOT NULL,          -- 'user_wallet' | 'platform_revenue' | 'merchant_payable'
  currency char(3) NOT NULL,
  UNIQUE (owner_id, kind, currency)
);

CREATE TABLE ledger_entries (
  id              bigserial PRIMARY KEY,
  transaction_id  uuid NOT NULL,             -- bir işlem = en az 2 satır, toplamı 0
  account_id      uuid NOT NULL REFERENCES ledger_accounts(id),
  amount_minor    bigint NOT NULL,           -- KURUŞ. Pozitif=alacak, negatif=borç
  currency        char(3) NOT NULL,
  reason          text NOT NULL,
  idempotency_key text UNIQUE,               -- çift işlemeyi imkânsız kılar
  created_at      timestamptz NOT NULL DEFAULT now()
);
-- Değişmezlik: UPDATE ve DELETE'i trigger ile engelle. Hata düzeltmesi = ters kayıt.
-- Bakiye türetilir: SELECT SUM(amount_minor) FROM ledger_entries WHERE account_id = $1;

CREATE OR REPLACE FUNCTION assert_balanced() RETURNS trigger AS $$
BEGIN
  IF (SELECT SUM(amount_minor) FROM ledger_entries WHERE transaction_id = NEW.transaction_id) <> 0
  THEN RAISE EXCEPTION 'Dengesiz işlem: %', NEW.transaction_id; END IF;
  RETURN NULL;
END $$ LANGUAGE plpgsql;
```

**Dört mutlak kural:**
1. **Para = tam sayı, minör birim (kuruş).** `double`/`float` **asla**.
   `0.1 + 0.2 != 0.3`. Dart'ta bile `int`.
2. **Idempotency key her yazma işleminde.** Mobil ağ istekleri tekrarlanır.
3. **Kart verisine asla dokunma.** iyzico'nun checkout form/hosted sayfası — kart bilgisi
   senin uygulamandan ve sunucundan hiç geçmez. PCI DSS SAQ-A kapsamında kalırsın. Kendi
   kart formunu yazarsan SAQ-D'ye düşersin, o bir denetim kâbusudur.
4. **Webhook güvenliği:** iyzico callback imzasını doğrula, event ID'lerini sakla, aynı
   event'i iki kez işleme.

## 5.2 Harita ve konum servisleri

### Neden Google Maps SDK değil

2026'da Google Maps Platform fiyatlaması değişti: eski havuzlanmış $200 aylık kredi
kaldırıldı, yerine **SKU başına** ücretsiz kota geldi — Essentials için ayda 10.000,
Pro için 5.000, Enterprise için 1.000 çağrı. Kotalar havuzlanmıyor; üç farklı SKU'ya
dokunan bir akış, üç küçük kovayı paralel tüketir. Sonrası 1.000 istek başına $2–$40.

Senin akışın tipik olarak: harita yükleme (SKU 1) + rota hesabı (SKU 2) + yer arama
(SKU 3) + geocoding (SKU 4). Küresel hedefleyen bir keşif uygulamasında bu maliyet
kullanıcı×oturum×etkileşim şeklinde büyür. Ayrıca stil ve overlay konusunda ToS kısıtları var.

### Kararım: **MapLibre + kendi/üçüncü taraf vektör tile + Valhalla**

| Katman | Seçim | Alternatif | Not |
|---|---|---|---|
| Harita render | `maplibre_gl` (olgun) veya `maplibre` (FFI/JNI rewrite) | Mapbox Maps Flutter SDK | MapLibre, Mapbox'ın 2020'de kapalı lisansa geçmeden önceki fork'u. Vendor-neutral |
| Vektör tile | MapTiler (cömert free) → self-hosted **Protomaps** (.pmtiles) | Mapbox tiles | Protomaps ölçeklendiğinde çok ucuz |
| Rota motoru | **Valhalla** (Docker, Apache-2.0) | GraphHopper, OSRM | Aşağıda |
| Geocoding | Nominatim (self-host) veya Photon | Google Geocoding | Public instance'da rate limit var |
| POI verisi | OSM Overpass API | Google Places | ODbL lisansına dikkat |

### Neden Valhalla (OSRM veya GraphHopper değil)

Üçü de yaya ve bisiklet profili sunar. Ayrım noktası: **senin filtrelerin costing'i
istek anında değiştiriyor.** Kullanıcı "doğa + bisiklet + tepe istemiyorum" seçtiğinde,
"kültür + yürüyerek + kısa yol" seçen başka bir kullanıcıyla **aynı anda** farklı
ağırlıklandırma istiyorsun.

- **OSRM** hız takıntılıdır ve contraction hierarchies'i önceden derler. Ağırlığı
  değiştirmek = tüm grafiği yeniden derlemek. Yapısal olarak uyumsuz.
- **Valhalla** her isteğe dinamik costing parametreleri alır (`bicycle_type`,
  `use_hills`, `use_roads`, `avoid_bad_surfaces`, `walkway_factor`, `use_living_streets`).
  İsochrone ve yükseklik verisi native. **Senin filtre matrisin doğrudan Valhalla costing
  JSON'una maplenir.**
- **GraphHopper** ortada; Apache-2.0 ve istek-anında farklı ağırlıklandırma yapabiliyor.
  Geçerli bir yedek.

```python
# Filtre → Valhalla costing eşlemesi
COSTING = {
    "walk":    ("pedestrian", {"walking_speed": 5.1, "walkway_factor": 1.0,
                               "sidewalk_factor": 1.0, "use_lit": 1.0}),
    "bike":    ("bicycle",    {"bicycle_type": "hybrid", "use_hills": 0.2,
                               "avoid_bad_surfaces": 0.7}),
    "scooter": ("bicycle",    {"bicycle_type": "city", "use_hills": 0.0,
                               "cycling_speed": 18}),
    "car":     ("auto",       {}),
    "transit": ("multimodal", {}),
}
```

### GPS iz kaydı ve map matching

Ham GPS izi **çirkindir** — binaların arasında zıplar, 20 m sapar. Doğrudan kaydetme:

```
Ham GPS noktaları
   → Kalman/median filtre (aykırı değerleri at, accuracy > 50m olanı düşür)
   → Valhalla trace_attributes (Meili map matching) ile yol ağına oturt
   → ST_Simplify (Douglas-Peucker, tolerans ~5m)
   → Kaydet
```

Bu, "kaç km yürüdün" sorusunun doğru cevaplanması için de şart — ham GPS izi gerçek
mesafeyi %15-30 fazla gösterir (gürültü kümülatif toplanır).

### Arka plan konum — en zor kısım

| Paket | Artı | Eksi |
|---|---|---|
| `geolocator` | Ücretsiz, basit, olgun | **Pil zekâsı sıfır** — ham GPS polling |
| `flutter_background_geolocation` | Hareket algılamalı (ivmeölçer/jiroskop/manyetometre); hareketsizken GPS'i kapatır | **Android release build'i için ticari lisans gerekir** |

**Önerim:** PoC'de `geolocator` + foreground service. Üretimde
`flutter_background_geolocation` lisansını bütçele — pil ömrü bu uygulamanın hayati
metriği ve elle yazmak aylar alır.

**Store onayı uyarısı:** Arka plan konum, App Store reddinin **1 numaralı sebebidir**.
- `NSLocationAlwaysAndWhenInUseUsageDescription` — spesifik, ikna edici
- Yalnızca "kullanırken" ile çalışan bir **fallback mod** mutlaka olsun
- İnceleme notlarına videoyla açıkla
- Android 14+ için `FOREGROUND_SERVICE_LOCATION` izni ve kalıcı bildirim

## 5.3 Jiroskop ve sensör yönetimi

### Önce bir kavram düzeltmesi

**Jiroskop sana yön vermez.** Jiroskop **açısal hız** verir (rad/s, üç eksende). Yön elde
etmek için ya integral alman gerekir — ki **drift** birikir, dakikada onlarca derece
kayar — ya da sensör füzyonu yapman gerekir:

```
ivmeölçer (yerçekimi → eğim, ama titreşimli)
    +  manyetometre (kuzey → yaw, ama metal/manyetik parazitli)
    +  jiroskop (hızlı ve pürüzsüz, ama drift'li)
    ═══ tamamlayıcı filtre (complementary) veya Madgwick/Mahony
    → kararlı quaternion / Euler açıları
```

İyi haber: platformlar bunu zaten yapıyor. Android `TYPE_ROTATION_VECTOR`,
iOS `CMDeviceMotion.attitude`. **Kendi Madgwick filtreni yazma** — platformun
füzyonlanmış çıktısını kullan.

### Street View iptal edildi — jiroskopla ne yapacaksın?

**1. Eğim telafili pusula (harita döndürme).** Kullanıcı yürürken harita onun baktığı
yöne dönmeli. Yaya navigasyonunda en çok istenen özellik. Ham manyetometre eğik telefonda
yanlış okur; füzyonlanmış heading gerekir.

**2. Aktivite tanıma → mod doğrulama + anti-fraud.** İvmeölçer imzasından yürüyor mu,
bisiklette mi, arabada mı anlarsın.

**3. Yaya ölü hesabı (PDR) — GPS olmadığında.** Tünel, kapalı çarşı, urban canyon.
Adım algılama (ivmeölçer zirveleri) + adım uzunluğu tahmini + heading. AllTrails/Komoot
bunu yapmıyor; iyi bir farklılaştırıcı.

**4. Cihaz duruşu → UI modu.** Telefon cepte → sesli mod, ekran kapalı. Elde ve dik →
detaylı görsel mod.

### Veri hattı — bunu yanlış yaparsan pili bitirir ve DB'yi şişirir

```
┌────────────────────────────────────────────────────────────────┐
│ SENSÖR OKUMA — Isolate (UI thread'e dokunma)                    │
│ sensors_plus: accelerometer 50Hz, gyroscope 50Hz, magneto 10Hz  │
│ → saniyede ~110 örnek → dakikada 6.600 → saatte 396.000         │
└────────────────────┬───────────────────────────────────────────┘
                     ▼
┌────────────────────────────────────────────────────────────────┐
│ RING BUFFER (bellek, sabit boyut ~10 sn = 500 örnek)            │
│ Sabit boyutlu dairesel dizi. Heap büyümez, GC baskısı yok.      │
└────────────────────┬───────────────────────────────────────────┘
                     ▼
┌────────────────────────────────────────────────────────────────┐
│ İŞLEME (Isolate) — HAM VERİYİ ASLA SAKLAMA                      │
│ • Füzyon → heading (quaternion)                                  │
│ • Adım algılama → step count                                     │
│ • Aktivite sınıflandırma → {still, walk, run, bike, vehicle}     │
└────────────────────┬───────────────────────────────────────────┘
                     ▼
┌────────────────────────────────────────────────────────────────┐
│ DRIFT (SQLite, WAL modu) — TOPLU YAZMA, 5 sn'de bir             │
│ trace_points(session_id, ts, lat, lon, alt, accuracy,           │
│              heading, speed, activity, step_delta)              │
│ → saatte ~720 satır. Ham veri saklasaydın 396.000 olurdu.       │
└────────────────────┬───────────────────────────────────────────┘
                     ▼
│ SENKRONİZASYON — Outbox pattern, WiFi + şarj tercihli           │
│ Gzip'li batch upload → sunucu doğrular → lokal işaretler        │
```

**Uygulama notları:**
- **Örnekleme hızını duruma göre değiştir.** Hareketsizken 1 Hz, yürürken 20 Hz,
  navigasyon aktifken 50 Hz. Sabit yüksek hız pil katilidir.
- **Drift'te WAL modu** aç (`PRAGMA journal_mode=WAL`) — okuma yazmayı bloklamaz.
- **Tek transaction'da toplu insert.** 100 ayrı INSERT vs 1 batch: ~40× fark.
- **Retention:** ham iz noktaları 30 gün sonra silinsin. Hem depolama hem KVKK gereği.

```dart
// Sensör → harita bağlantısı: yine imperatif, rebuild yok
class _NavMapState extends ConsumerState<NavMap> {
  MapLibreMapController? _c;
  StreamSubscription? _sub;
  double _lastBearing = 0;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(headingStreamProvider.stream)
        .where((h) => (h - _lastBearing).abs() > 2.0)     // 2°'den küçük değişimi yok say
        .throttleTime(const Duration(milliseconds: 100))  // max 10 fps kamera güncellemesi
        .listen((h) {
          _lastBearing = h;
          _c?.animateCamera(CameraUpdate.bearingTo(h), duration: 200.ms);
        });
  }
  // build() içinde konum/heading watch edilmiyor → harita hiç rebuild olmuyor
}
```

Bu üç satır tipik olarak saniyede 50 kamera güncellemesini 10'a indirir ve jank'ı bitirir.

### Anti-fraud: "metre başına bağış" fikrinin gölge tarafı

Dokümanının son cümlesindeki bakanlık/bağış fikri güzel — ama **doğrudan bir finansal
teşvik** yaratıyor: kullanıcı yürümeden yürümüş gibi görünürse para kazanır. Savunma:

1. **Sahte konum tespiti:** Android `Location.isFromMockProvider()`, iOS jailbreak tespiti
2. **Fiziksel makullük:** hız, ivme, dönüş yarıçapı insan yürüyüşüyle tutarlı mı
3. **Çapraz doğrulama:** İvmeölçer adım sayısı GPS mesafesiyle uyumlu mu?
   (Sahte GPS'te ivmeölçer sabittir — **en güçlü sinyal budur**)
4. **Cihaz bütünlüğü:** Play Integrity API / App Attest — scriptli istemciyi eler
5. **Sunucu tarafı hesap:** Mesafeyi **asla** istemciden alma. Ham izi gönder, sunucu
   map matching yapıp kendi hesaplasın
6. **Oran limitleri:** günlük maksimum ödüllendirilebilir mesafe

---

# 6. Siber Güvenlik

Çerçeve olarak **OWASP MASVS** (standart), **MASTG** (test rehberi) ve **MASWE**
(zayıflık listesi) kullan.

## 6.1 Katmanlı model

```
┌─ İSTEMCİ ─────────────────────────────────────────────────────┐
│ • Anahtarlar: flutter_secure_storage (iOS Keychain / Android   │
│   Keystore — donanım destekli). SharedPreferences ASLA         │
│ • Lokal DB: SQLCipher + Keystore'daki anahtar                   │
│ • TLS 1.3 + certificate pinning (SPKI hash, EN AZ 2 PIN:       │
│   mevcut + yedek — yoksa sertifika dönünce app'i tuğlalarsın)  │
│ • Kök/jailbreak tespiti (caydırıcı, engel değil)               │
│ • Ekran görüntüsü engelleme (FLAG_SECURE) — ödeme ekranlarında  │
│ • flutter build --obfuscate --split-debug-info                  │
│ • Play Integrity / App Attest ile cihaz bütünlüğü              │
└───────────────────────────────────────────────────────────────┘
┌─ AKTARIM ─────────────────────────────────────────────────────┐
│ • Sadece HTTPS. cleartextTrafficPermitted=false                │
│ • Kısa ömürlü JWT (1 sa) + rotasyonlu refresh token            │
│ • Hassas veri asla URL query'de (loglara düşer)                │
└───────────────────────────────────────────────────────────────┘
┌─ SUNUCU ──────────────────────────────────────────────────────┐
│ • Row Level Security HER TABLODA — istisnasız                  │
│ • Sunucu tarafı doğrulama; istemciye asla güvenme              │
│ • Rate limiting (IP + kullanıcı + endpoint)                     │
│ • pgcrypto ile sütun düzeyi şifreleme (PII)                    │
│ • Denetim günlüğü (audit log), değişmez                        │
│ • service_role anahtarı SADECE sunucuda. Asla istemcide        │
└───────────────────────────────────────────────────────────────┘
```

## 6.2 Konum verisi — özel bir tehlike sınıfı

Bir kullanıcının rota izleri şunları ifşa eder: **ev adresi** (her izin başlangıcı),
**iş yeri**, günlük rutin, ibadethane ziyaretleri (dini inanç), klinik ziyaretleri
(sağlık), parti binası (siyasi görüş). Bunların birkaçı GDPR'da "özel nitelikli veri"
kategorisine girer.

```sql
-- 1. UÇ BUDAMA (endpoint trimming) — ev adresi koruması
--    Yayınlanan her rotanın ilk ve son 150 metresi kırpılır.
CREATE OR REPLACE FUNCTION publish_geometry(g geography, trim_m double precision DEFAULT 150)
RETURNS geography AS $$
  SELECT ST_LineSubstring(
           g::geometry,
           LEAST(trim_m / NULLIF(ST_Length(g),0), 0.4),
           GREATEST(1 - trim_m / NULLIF(ST_Length(g),0), 0.6)
         )::geography;
$$ LANGUAGE sql IMMUTABLE;

-- 2. AYRIŞTIRMA: özel ham izler ≠ yayınlanmış rota
--    raw_traces  → sadece sahibi, 30 gün retention, şifreli
--    routes.geom → herkese açık, budanmış, basitleştirilmiş
```

**3. Isı haritalarında k-anonimlik.** Bir hücrede 5'ten az kullanıcı varsa gösterme —
yoksa tek kişinin hareketini ifşa edersin. H3 hex grid + `HAVING COUNT(DISTINCT user_id) >= 5`.

**4. Varsayılan gizli.** Yeni rota `status='draft'`. Yayınlamak açık bir eylem olmalı.

**5. Silme hakkı gerçekten çalışmalı.** `ON DELETE CASCADE` + Storage medyasının silinmesi
+ yedeklerden düşme politikası. Test et.

## 6.3 Supabase RLS — istemci doğrudan DB'ye konuşuyor

Supabase'de mobil istemci Postgres'e (PostgREST üzerinden) doğrudan konuşur. Bu,
geliştirme hızının kaynağı **ve** en büyük risktir. Bir tabloda RLS yoksa veya politika
gevşekse, o tablo **internete açıktır**.

```sql
ALTER TABLE routes ENABLE ROW LEVEL SECURITY;
ALTER TABLE routes FORCE ROW LEVEL SECURITY;   -- tablo sahibini bile kapsar

CREATE POLICY routes_select ON routes FOR SELECT
  USING (status = 'published' OR creator_id = (SELECT auth.uid()));

CREATE POLICY routes_insert ON routes FOR INSERT
  WITH CHECK (creator_id = (SELECT auth.uid()));

CREATE POLICY routes_update ON routes FOR UPDATE
  USING (creator_id = (SELECT auth.uid()))
  WITH CHECK (creator_id = (SELECT auth.uid()));

-- İstemcinin DEĞİŞTİREMEYECEĞİ sütunlar trigger ile korunur:
CREATE OR REPLACE FUNCTION protect_computed_cols() RETURNS trigger AS $$
BEGIN
  NEW.star_count       := OLD.star_count;
  NEW.hotness          := OLD.hotness;
  NEW.completion_count := OLD.completion_count;
  RETURN NEW;
END $$ LANGUAGE plpgsql;
CREATE TRIGGER routes_protect BEFORE UPDATE ON routes
  FOR EACH ROW EXECUTE FUNCTION protect_computed_cols();
```

> **RLS test etmeyi CI'a koy.** `pgTAP` ile "anon rolü draft rotayı göremiyor" testi yaz.
> Bu, elle unutulacak tek şeydir ve unutulduğunda tüm veritabanın açığa çıkar.

**RLS performans tuzağı:** Politikadaki `auth.uid()` her satır için çağrılabilir.
`(SELECT auth.uid())` şeklinde sarmalarsan Postgres bunu bir kez hesaplar (InitPlan).
Büyük tablolarda 10× fark.

## 6.4 Asla istemciye güvenme — somut liste

| İstemci ne diyor | Sunucu ne yapmalı |
|---|---|
| "8.2 km yürüdüm" | Ham izi al, map match yap, `ST_Length` ile **kendin hesapla** |
| "Bu rotaya yıldız ver" | `auth.uid()`'i JWT'den al, gövdeden değil |
| "Bakiyem 500 TL" | Defterden `SUM()` ile hesapla |
| "Ben premium kullanıcıyım" | Abonelik tablosundan doğrula |
| "Bu rotayı tamamladım" | GPS izi rotayla örtüşüyor mu (`ST_HausdorffDistance`), süre makul mü |

## 6.5 Sırlar (secrets)

```bash
flutter build appbundle --dart-define-from-file=config/prod.json
```

```dart
// ⚠️ Binary'ye giren HER ŞEY çıkarılabilir. --dart-define obfuscation DEĞİLDİR.
//   İstemcide OLABİLİR : Supabase anon key (RLS onu sınırlıyor), tile public token, Sentry DSN
//   İstemcide ASLA     : service_role key, Stripe secret key, DB şifresi,
//                        LLM API anahtarı, webhook signing secret
```

`.env` dosyasını `.gitignore`'a koy ve repoya girmediğini `gitleaks` pre-commit hook'uyla
zorla. **Bir kez push edilen sır, force-push'la silinse bile sızmış sayılır** — rotasyon şart.

---

# 7. Sorun Giderme ve Süreç Yönetimi

## 7.1 Seni bekleyen 12 zorluk (ve panzehirleri)

| # | Zorluk | Ne zaman çarpar | Panzehir |
|---|---|---|---|
| 1 | **Kapsam kayması** | Hafta 3 | Faz kilidi. Yeni fikir → `docs/backlog.md`, koda değil |
| 2 | **Harita rebuild jank'ı** | İlk gerçek cihaz testi | §4.3. Baştan doğru kur |
| 3 | **iOS arka plan konum reddi** | İlk submission | Kullanırken-modu fallback + video açıklama |
| 4 | **Simülatörde sensör/GPS yok** | Hafta 2 | İlk günden gerçek cihaz. GPX replay altyapısı kur |
| 5 | **PostGIS sequential scan** | 10k satırda | Her yeni sorguda `EXPLAIN ANALYZE`. `ST_DWithin` kullan |
| 6 | **Flutter 3.44 Material paket ayrımı** | Bir sonraki minor'da | Sürüm pinle, FVM, kendi widget sarmalayıcıların |
| 7 | **iOS imzalama/provisioning cehennemi** | İlk iOS build | Fastlane Match. İlk seferde 1 tam gün ayır, normal bu |
| 8 | **Release-only crash** | Beta | Sentry + `--split-debug-info` sembollerini **her build'de yükle** |
| 9 | **Plugin tek platformda bozuk** | Rastgele | Ports & Adapters. Platform channel yazmayı bir kez öğren |
| 10 | **Solo'da code review yok** | Sürekli | Claude Code'u reviewer olarak kullan. 24 saat kuralı: dünkü kodunu bugün oku |
| 11 | **Store onayı 2-4 tur** | Launch | 3 hafta tampon. İlk submission'ı Faz 3'te *deneme* olarak yap |
| 12 | **Motivasyon çöküşü** | Hafta 8-12 | Her fazın sonunda **gösterilebilir** bir şey olsun. Demo videosu çek |

## 7.2 Hata ayıklama metodolojisi

```
1. YENİDEN ÜRET     → Deterministik minimal repro yoksa hata ayıklamıyorsun, tahmin ediyorsun
2. OKU              → Stack trace'in TAMAMINI oku. Cevap %70 ihtimalle 3. satırda
3. YALIT            → git bisect. 20 commit'i 5 adımda tarar
4. KATMANI BUL      → UI mi? State mi? Ağ mı? DB mi? Platform mu? Her sınıra log koy
5. ARAŞTIR          → Plugin'in GitHub issue'ları. %60 ihtimalle biri yaşamış
6. İZOLE TEST       → Boş bir Flutter projesinde sadece o plugin'le tekrar dene
7. SOR              → Claude'a: kod + tam hata + denediklerin + beklenen davranış
```

**Yapma:** `flutter clean` + `pod install` + yeniden başlat kombinasyonunu refleks haline
getirme. Bazen işe yarar ve **bu daha kötüdür** — nedeni öğrenmemiş olursun, hata geri gelir.

## 7.3 Karar kaydı (ADR)

Her geri döndürülmesi zor karar için 1 sayfalık bir ADR yaz.

**Neden solo geliştiricinin buna daha çok ihtiyacı var:** Ekipte kararlar konuşulur,
konuşma hatırlanır. Solo'da 3 ay sonra kendine "ben bunu neden böyle yapmıştım?" diye
sorarsın ve cevabın yoktur. Ayrıca Claude Code'a bağlam verirken paha biçilmezdir.

**Tek/çift yönlü kapı çerçevesi:**
- **Çift yönlü kapı** (geri alınabilir): renk paleti, klasör adı, minör paket seçimi
  → **hızlı karar ver**, ADR yazma
- **Tek yönlü kapı** (geri alınamaz/pahalı): framework, veritabanı, auth sağlayıcı,
  para modeli, şema, **bundle ID** → **yavaş karar ver**, ADR yaz

## 7.4 Test stratejisi

```
       /\        E2E (integration_test) — %5
      /  \       Kritik akışlar: login → rota çiz → kaydet → gör
     /────\      Widget + Golden — %25
    /      \     Design system bileşenleri, ekran layout regresyonu
   /────────\    Unit — %70
  /__________\   Domain mantığı, ranking, mesafe, costing eşlemesi, ledger
```

**Mobil-spesifik zorluklar:**
- **GPS'i CI'da test edemezsin.** `LocationPort` arayüzü + `FakeLocationSource`
  (GPX replay). Testte gerçek bir Kadıköy yürüyüşünü oynat.
- **Golden test'ler platform-bağımlı.** Font rendering farklı. CI'da Linux, lokalde
  macOS → sahte fail. Golden'ları CI platformunda üret.
- **Sensör testi:** ivmeölçer verisini kaydet (JSON), testte replay et.

## 7.5 Dokümanındaki iki tasarım kararına itirazım

**1. "Rotayı yürürken pop-up reklam çıkacak"**

- **Güvenlik:** Karşıdan karşıya geçen birinin ekranını modal ile kaplıyorsun.
  Gerçek fiziksel risk.
- **UX:** Navigasyon esnasında modal, mobil UX'in en sevilmeyen kalıbı.
- **Store riski:** Apple ve Google navigasyon sırasında girişimsel reklamlara karşı
  giderek sertleşiyor.

**Alternatif — aynı geliri, daha iyi deneyimle:**
- Geofence tetikli **sessiz bildirim** ("40 m ilerideki X fırınında %15 indirim")
- Harita üstünde **sponsorlu POI pin'i** (ayırt edilir, tıklanabilir, engellemez)
- **Doğal durak noktalarında kart**: kullanıcı 30 sn'den fazla durduysa
- Rota tamamlama ekranında **"Bu rotadaki fırsatlar"** bölümü

Bunlar daha yüksek tıklama oranı verir çünkü kullanıcı rahatsız değil, hazır durumda.

**2. "Dünyanın her noktasında kullanım"**

Doğru bir vizyon, yanlış bir v1 stratejisi. Her şehir ayrı OSM extract'i, ayrı Valhalla
tile'ı, ayrı POI kalitesi, ayrı dil demek. Ayrıca boş bir harita kullanıcıyı bir kez
kaybettirir ve geri getirmez.

**Öneri:** **Tek şehirde derinleş.** İstanbul'da 200 kaliteli rota, dünyada 200 dağınık
rotadan sonsuz kez değerlidir.

## 7.6 AI rota üretimi — mimari (Faz 5)

En akıllı fikrin, ama en kolay yanlış yapılanı da. **LLM'e koordinat ürettirme.**
Halüsinasyon görür; nehrin ortasından geçen rota üretir.

```
1. POI ÇIKARMA      Overpass API → OSM'den kategori bazlı POI'ler
                    (tourism=museum, historic=*, amenity=cafe, natural=*)
2. KÜMELEME         H3 hex indeksleme + DBSCAN → yürünebilir mesafede POI kümeleri
3. SEÇİM            Küme içinden 5-9 POI seç (popülerlik + çeşitlilik + kategori uyumu)
4. SIRALAMA         TSP yaklaşımı → Valhalla /optimized_route
5. GEOMETRİ         Valhalla /route ile gerçek yürüme yolu  ← TEK GEOMETRİ KAYNAĞI
6. ANLATI           LLM'e SADECE metin yazdır: başlık, açıklama, geçiş cümleleri, ipuçları
7. DOĞRULAMA        Uzunluk makul mü? Otoyoldan geçiyor mu? Kendini kesiyor mu?
                    Mevcut rotalarla %70+ örtüşüyor mu (ST_HausdorffDistance)?
8. KUYRUK           source='ai', status='draft' → insan onayı → published
```

**LLM'in işi metin yazmak, harita çizmek değil.**

**Maliyet:** Toplu (batch) offline çalıştır. 200 rota × ~2000 token ≈ birkaç dolar.

**Öneri motoru:** Baştan sinir ağı kurma. Sıra:
1. **İçerik bazlı** (Faz 5): rota açıklamalarını `pgvector` ile embed et. ~50 satır kod.
2. **İşbirlikçi filtreleme** (1000+ kullanıcıda)
3. **Hibrit + öğrenen sıralama** (10k+ kullanıcıda)

200 kullanıcıyla two-tower model kurmak, veri olmadan model eğitmektir.

---

# 8. Faz faz uygulama planı

### Faz 0 — Temel (2 hafta)
> ⏰ **Takvim uyarısı:** 31 Ağustos 2026'dan itibaren Google Play, yeni uygulamalar ve
> güncellemelerde **API 36 (Android 16)** hedefini zorunlu kılıyor (mevcut uygulamalarda
> minimum API 35). Baştan `targetSdk 36` ile başla.

- [ ] Nötr bundle ID (ürün adından bağımsız — bkz. ADR-0006)
- [ ] Monorepo + melos, FVM ile Flutter 3.44.7 pin
- [ ] `analysis_options.yaml` sert kurallar; `packages/core` içinde `flutter` import yasağı
- [ ] GitHub repo, branch protection, CI (analyze + test + format)
- [ ] `docker-compose.yml`: postgres+postgis, valhalla, api
- [ ] Supabase projesi, ilk migration, RLS iskeleti
- [ ] Design system iskeleti (tokens, tipografi, WfButton/WfCard)
- [ ] i18n kurulumu (ARB, tr + en) — **şimdi, sonra değil**
- [ ] Sentry
- [ ] ADR-0001..0005 (framework, DB, backend, harita, state)
- [ ] North Star metriği tanımı

### Faz 1 — Walking skeleton (5 hafta)
- [ ] Supabase Auth (email + Google + Apple — Apple, iOS'ta üçüncü taraf login varsa **zorunlu**)
- [ ] Profil oluşturma
- [ ] Harita ekranı (MapLibre) + kullanıcı konumu
- [ ] **Rota çizim editörü**: waypoint ekle/taşı/sil, undo/redo (Command pattern), Valhalla snap
- [ ] Rota kaydetme (PostGIS LineString + preview geometri)
- [ ] Rota listesi + detay ekranı
- [ ] Offline-first: Drift cache + outbox senkronizasyon
- [ ] 🎯 **Demo:** Giriş yap, rota çiz, kaydet, listede gör

### Faz 2 — Keşif ve sosyal sinyal (5 hafta)
- [ ] Filtre akışı (mod → kategori → sonuç)
- [ ] Coğrafi keşif sorgusu + hotness sıralaması
- [ ] Yıldızlama (optimistic UI, trigger'lı sayaç)
- [ ] Yorumlar + moderasyon iskeleti (raporla/engelle)
- [ ] Rota metrikleri (uzunluk, süre, yükseklik, yoğunluk)
- [ ] Kullanıcı profili + o kullanıcının rotaları
- [ ] Erişilebilirlik geçişi
- [ ] 🎯 **Demo:** Filtrele, keşfet, yıldızla, yorumla

### Faz 3 — Navigasyon (4 hafta)
- [ ] Valhalla turn-by-turn + manevra listesi
- [ ] Sesli yönlendirme (TTS, çok dilli)
- [ ] Arka plan konum + foreground service + pil optimizasyonu
- [ ] Sensör füzyonu → heading → harita döndürme
- [ ] Rota sapma tespiti + yeniden rotalama (sealed state machine)
- [ ] Offline harita indirme (bölge bazlı .pmtiles)
- [ ] GPX import/export
- [ ] Rota tamamlama + iz kaydı + map matching
- [ ] 🎯 **Demo:** Gerçekten bir rotayı yürü, navigasyon çalışsın

### Faz 4 — Sosyal graf (4 hafta)
- [ ] Takip/takipçi
- [ ] Akış (takip edilenlerin aktivitesi)
- [ ] Rota fotoğrafı/videosu (Supabase Storage + transform)
- [ ] **İçerik moderasyon hattı** (otomatik tarama + rapor kuyruğu + 24s SLA)
- [ ] Bildirimler (FCM/APNs)
- [ ] 🎯 **Demo:** Sosyal döngü çalışıyor

### Faz 5 — AI (4 hafta)
- [ ] Overpass POI çıkarma hattı
- [ ] H3 + DBSCAN kümeleme
- [ ] TSP + Valhalla optimized_route
- [ ] LLM anlatı üretimi + doğrulama
- [ ] pgvector içerik bazlı öneri
- [ ] Konum bazlı akıllı bildirimler
- [ ] 🎯 **Demo:** Boş şehir AI rotalarıyla doldu

### Faz 6+ — Ticarileşme, web, giyilebilir
Hukuki danışmanlık sonrası. **İsim/marka kararı burada kesinleşir (ADR-0006).**

---

## Kaynaklar

- [Flutter release notes](https://docs.flutter.dev/release/release-notes) · [Flutter 3.44 / Dart 3.12](https://www.cmarix.com/blog/latest-flutter-version/) · [Desteklenen platformlar](https://docs.flutter.dev/reference/supported-platforms)
- [Riverpod 3.0](https://medium.com/@lee645521797/flutter-riverpod-3-0-released-a-major-redesign-of-the-state-management-framework-f7e31f19b179) · [Flutter state management 2026](https://asoasis.tech/articles/2026-04-17-2054-flutter-bloc-vs-riverpod-comparison-2026/)
- [Flutter local database landscape 2026 (Isar/Hive bakım durumu)](https://luci-studio.com/blog/the-flutter-local-database-landscape-in-2026-a-maintenance-first-guide-fe6d267c/)
- [Supabase PostGIS](https://supabase.com/docs/guides/database/extensions/postgis) · [Supabase pricing 2026](https://uibakery.io/blog/supabase-pricing)
- [Google Maps Platform pricing](https://developers.google.com/maps/billing-and-pricing/overview) · [2026 SKU değişiklikleri](https://developers.google.com/maps/billing-and-pricing/faq)
- [MapLibre Flutter](https://pub.dev/packages/maplibre_gl) · [maplibre (FFI rewrite)](https://pub.dev/packages/maplibre)
- [GraphHopper vs OSRM vs Valhalla 2026](https://www.pistack.xyz/posts/2026-04-25-graphhopper-vs-osrm-vs-valhalla-self-hosted-routing-engines-guide-2026/)
- [Stripe Connect](https://stripe.com/connect/features) · [Stripe Sessions 2026](https://stripe.com/blog/everything-we-announced-at-sessions-2026)
- [OWASP MASVS](https://mas.owasp.org/MASVS/) · [OWASP MASTG](https://mas.owasp.org/MASTG/)
- [flutter_background_geolocation](https://pub.dev/packages/flutter_background_geolocation) · [geolocator](https://pub.dev/packages/geolocator)
- [Google Play target API gereklilikleri](https://support.google.com/googleplay/android-developer/answer/11926878)

> **Sürüm notu:** Bu dokümandaki sürüm numaraları 30 Temmuz 2026 itibarıyla
> doğrulanmıştır. Paket sürümleri hızlı değişir — `pubspec.yaml`'a yazmadan önce
> `pub.dev`'den teyit et.
