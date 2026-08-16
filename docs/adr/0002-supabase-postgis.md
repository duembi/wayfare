# ADR-0002: Supabase + PostGIS (Firebase yerine)

- **Durum:** Kabul edildi
- **Tarih:** 2026-07-30
- **Kapı tipi:** Tek yönlü (geri alınamaz)
- **Karar veren:** Emre

## Bağlam

Uygulamanın birinci sınıf veri tipi bir çizgidir (LineString — rota geometrisi). Her
temel sorgu coğrafi: "5 km yakınımdaki kültür rotalarını getir", "bu rotanın uzunluğu
kaç metre", "bu iki rota %70 örtüşüyor mu" (duplicate tespiti). Solo geliştirici,
PoC/v1 aşaması, backend'i sıfırdan işletecek zaman/bütçe yok.

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|
| Firebase Firestore | Hız, olgun SDK, geniş ekosistem | Native coğrafi tip/sorgu yok — geohash prefix hack'i gerekir, LineString diye bir şey yok; rota geometrisini JSON blob olarak tutup client'ta filtrelemek zorunda kalırsın | Elemeye yeter — mimari uyumsuzluk, ürünün temel değer önerisiyle çakışıyor |
| MongoDB (+Atlas) | `2dsphere` indeks, `$near`/`$geoIntersects` çalışır | LineString üzerinde uzunluk/basitleştirme/segment işlemleri yok | Orta — coğrafi ihtiyacın yarısını karşılar, kalanı elle yazılır |
| Kendi sunucun (VPS + ham Postgres) | Tam kontrol | Auth, RLS, storage, realtime, backup, TLS, monitoring — hepsi sıfırdan, solo geliştirici için aylarca sürer | Çok yüksek — PoC'yi öldürür |
| Supabase (Postgres+PostGIS+RLS+Auth+Storage) | PostGIS'in tam gücü (`ST_DWithin`, `ST_Length`, `ST_Simplify`, GIST indeks) + hazır Auth/RLS/Storage/Realtime | Edge Function'larda cold start ve süre limiti — ağır/uzun işler için uygun değil | Düşük-orta — ağır işler için ayrı bir servise ihtiyaç var (bkz. Karar) |

## Karar

**Supabase (Postgres + PostGIS + RLS + Auth + Storage) + ayrı Dockerize FastAPI
servisi** (`services/api`) ağır/uzun işler için (routing proxy, AI pipeline). Hibrit —
"modüler monolit", mikroservis değil.

## Sonuçlar

- **Olumlu:** PostGIS'in endüstri standardı coğrafi fonksiyonları (`ST_DWithin` GIST
  indeksini kullanır, `ST_Distance` kullanmaz — 100k rotada 800ms'e karşı 4ms farkı
  yaratır), RLS ile satır seviyesi güvenlik, Auth+Storage hazır gelir.
- **Olumsuz / kabul edilen borç:** İki ayrı backend parçası (Supabase + `services/api`)
  senkron tutulmalı. Supabase'in yönetilen sürümüyle yerel CLI'nin desteklediği Postgres
  sürümü arasında fark çıkabiliyor — Ç8'de yerel CLI `major_version=16`'yı reddetti
  (imaj hattı 15'ten 17'ye atlamış), 17'de bırakıldı; gerçek proje açılınca
  karşılaştırılıp gerekirse düzeltilecek.
- **Geri alma maliyeti:** Çok yüksek — şema PostGIS'e özel fonksiyon/indekslerle
  kurulu. Firebase'e dönmek rota geometrisini JSON blob'a indirgemek demek, bu da
  ürünün temel değer önerisini (coğrafi keşif) zayıflatır.

## Yeniden değerlendirme tetikleyicisi

Edge Function limitleri (cold start, süre) `services/api`'nin kapsamını büyük ölçüde
aşacak kadar genişlerse, **veya** Supabase'in maliyet modeli ölçekte (belirli bir
aktif kullanıcı eşiğinin üstünde) VPS + ham Postgres'ten belirgin şekilde pahalıya
gelmeye başlarsa.
