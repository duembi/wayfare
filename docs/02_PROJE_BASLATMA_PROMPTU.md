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
