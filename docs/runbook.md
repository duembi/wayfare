# Runbook — Lokal ortam

## İlk kurulum
```bash
fvm install 3.44.7 && fvm use 3.44.7
dart pub global activate melos
melos bootstrap
docker compose -f infra/docker-compose.yml up -d
```

Valhalla ilk açılışta OSM extract indirir ve tile üretir: **~20 dk, ~4 GB disk**.
`docker compose logs -f valhalla` ile izle.

## Günlük
```bash
make up                 # altyapı
melos run gen           # build_runner watch (ayrı terminalde)
fvm flutter run -d <cihaz> --dart-define-from-file=config/dev.json
```

## Sık sorunlar

| Belirti | Sebep | Çözüm |
|---|---|---|
| `pod install` başarısız | CocoaPods repo bayat | `cd ios && pod repo update && pod install` |
| Valhalla 404 | Tile üretimi bitmemiş | Logları bekle |
| RLS "permission denied" | Politika eksik veya `auth.uid()` null | JWT gönderiliyor mu kontrol et |
| Golden test CI'da fail, lokalde geçiyor | Platform font rendering farkı | Golden'ları CI platformunda üret |
| Harita jank | Widget rebuild oluyor | `perf-profiler` ajanını çağır |
| `flutter run` cihazı görmüyor | USB debugging / trust | `flutter devices`, kabloyu değiştir |
| iOS build "provisioning profile" hatası | İmzalama | Fastlane Match. İlk sefer 1 gün sürer, normal |
| Release'de crash var, debug'da yok | Obfuscation / tree shaking | Sentry'ye sembol yükle, `--split-debug-info` |

## Performans ölçümü
```bash
fvm flutter run --profile --trace-startup   # GERÇEK CİHAZDA
```
Debug modda veya simülatörde ölçme — sonuçlar yanıltıcıdır.
DevTools'ta **UI thread** ile **raster thread**'i ayrı ayrı incele; çözümleri farklı.

## Veritabanı
```bash
supabase migration new <ad>
supabase db push
supabase db lint
docker compose exec db psql -U postgres -d wayfare   # doğrudan psql
```
