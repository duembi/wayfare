# Runbook — Lokal ortam

## İlk kurulum
```bash
fvm install 3.44.7 && fvm use 3.44.7
dart pub global activate melos
melos bootstrap

# Docker Desktop kurulu olmalı (brew install --cask docker → Docker.app'i bir kez
# elle aç, lisans/onboarding ekranı GUI etkileşimi ister, script'lenemez).
cp infra/.env.example infra/.env
make up

# Supabase CLI kurulu olmalı (brew install supabase/tap/supabase). infra/supabase/
# İÇİNDE değil, infra/ İÇİNDEN çalıştır — supabase init her zaman kendi supabase/
# alt klasörünü cwd'ye göre oluşturur, yanlış yerden çalıştırırsan infra/supabase/supabase/
# gibi yanlış bir iç içelik çıkar.
cd infra/supabase && supabase start && cd ../..
```

Valhalla ilk açılışta OSM extract indirir ve tile üretir: bu makinede gerçekten
ölçüldü — **Türkiye extract'i ~30 dk, ~2.9 GB disk** (`infra/valhalla/custom_files/`).
`docker compose -f infra/docker-compose.yml logs -f valhalla` ile izle.

## Günlük
```bash
make up                 # infra: db + api + valhalla
melos run gen            # build_runner watch (ayrı terminalde, henüz codegen kullanan paket yok)
fvm flutter run -d <cihaz> --dart-define=SENTRY_DSN=... --dart-define-from-file=config/dev.json
```

## Sık sorunlar

| Belirti | Sebep | Çözüm |
|---|---|---|
| `pod install` başarısız | CocoaPods repo bayat | `cd ios && pod repo update && pod install` |
| Valhalla 404 | Tile üretimi bitmemiş | Logları bekle (~30 dk, bkz. yukarısı) |
| Supabase RLS "permission denied for table" | Tabloya `authenticated`/`anon` rolüne **GRANT verilmemiş** — RLS politikaları yalnızca rol zaten temel tablo yetkisine sahipse devreye girer. Ç8'de gerçekten yaşandı (`profiles` tablosunda) | Migration'a `grant select, insert, update on <tablo> to authenticated;` (+ gerekiyorsa `anon`) ekle |
| Supabase RLS "new row violates row-level security policy" | GRANT var ama politika koşulu (`auth.uid() = ...`) sağlanmıyor, veya JWT gönderilmiyor | Politikayı ve `auth.uid()`'in null olup olmadığını kontrol et |
| `supabase start` "Invalid db.major_version" | CLI'nin yerel imaj hattı her sürümü desteklemiyor (bu projede 16 reddedildi, 17 kullanılıyor — bkz. `infra/supabase/config.toml` yorumu ve ADR-0002) | `major_version`'ı CLI'nin kabul ettiği bir değere çek, `supabase start` ile doğrula |
| `melos run analyze`/`test`/`format`/`bootstrap` sonsuz döngüye giriyor | Bu dördü melos'un KENDİ built-in komutları — aynı adla özel script tanımlayıp içeride tekrar çağırmak kendi kendine döngü yaratıyor (Ç2'de yaşandı) | Bunları `melos run` OLMADAN, doğrudan çağır: `melos analyze`, `melos test`, `melos format`, `melos bootstrap` |
| Golden test CI'da fail, lokalde geçiyor | Platform font rendering farkı | Golden'ları CI platformunda üret |
| Harita jank | Widget rebuild oluyor | `perf-profiler` ajanını çağır |
| `flutter run` cihazı görmüyor | USB debugging / trust | `flutter devices`, kabloyu değiştir |
| iOS build "provisioning profile" hatası | İmzalama | Fastlane Match. İlk sefer 1 gün sürer, normal |
| Release'de crash var, debug'da yok | Obfuscation / tree shaking | Sentry'ye sembol yükle, `--split-debug-info` (Ç7'de CI adımı yazıldı ama henüz kapalı — gerçek DSN/release pipeline'ı geldiğinde açılacak) |
| Android build'de "plugin applies KGP" uyarısı | `sentry_flutter` hâlâ kendi Kotlin Gradle Plugin'ini uyguluyor — bilinen upstream sorunu (getsentry/sentry-dart#3738), henüz build'i kırmıyor | Yok sayılabilir; sentry_flutter'ın v10'u (Built-in Kotlin migration'ı tamamlanmış) çıkınca güncelle |

## Performans ölçümü
```bash
fvm flutter run --profile --trace-startup   # GERÇEK CİHAZDA
```
Debug modda veya simülatörde ölçme — sonuçlar yanıltıcıdır.
DevTools'ta **UI thread** ile **raster thread**'i ayrı ayrı incele; çözümleri farklı.

## Veritabanı

İki ayrı yerel Postgres var, karıştırma:
- `infra/docker-compose.yml`'in `db` servisi (port **5432**) — Ç4'ün genel amaçlı
  postgis+pgvector+pg_cron container'ı, `make db-shell` ile bağlan.
- `infra/supabase/` (Supabase CLI, port **54322**) — Auth/Storage/Realtime/Studio
  içeren tam Supabase stack'i, migration'lar burada yaşıyor.

```bash
# Supabase migration akışı (infra/supabase/ altında)
supabase migration new <ad>
supabase db reset          # migration'ları sıfırdan uygula (lokal)
supabase test db           # pgTAP testlerini çalıştır
supabase db push           # uzak projeye gönder (henüz bir uzak proje yok)

# Ç4'ün kendi db'sine doğrudan psql
make db-shell
```
