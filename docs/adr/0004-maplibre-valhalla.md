# ADR-0004: MapLibre + Valhalla (Google Maps Platform yerine)

- **Durum:** Kabul edildi
- **Tarih:** 2026-07-30
- **Kapı tipi:** Tek yönlü (geri alınamaz — bkz. Sonuçlar için katman ayrımı)
- **Karar veren:** Emre

## Bağlam

2026'da Google Maps Platform fiyatlaması SKU başına ücretsiz kotaya geçti
(havuzlanmıyor): Essentials 10.000/ay, Pro 5.000/ay, Enterprise 1.000/ay, sonrası
1.000 istek başına $2-40. Tipik akışımız (harita yükleme + rota hesabı + yer arama +
geocoding) 4 farklı SKU'ya dokunuyor. Ayrıca ürünün kategori × ulaşım modu filtre
matrisi, rota motorunun **istek anında** costing değiştirebilmesini gerektiriyor.

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|
| Google Maps Platform + Directions API | En olgun ekosistem, en iyi POI/geocoding verisi | SKU başına ayrı, havuzlanmayan kota; küresel ölçekte kullanıcı×oturum×etkileşim ile öngörülemez büyüyen maliyet; ToS stil/overlay kısıtları | Yüksek ve öngörülemez |
| MapLibre + OSRM | Vendor-neutral, ücretsiz render, hızlı rota hesabı | OSRM contraction hierarchies'i önceden derler — costing'i (filtre matrisi) değiştirmek tüm grafiği yeniden derlemek demek; istek-anında dinamik ağırlıklandırmayla yapısal olarak uyumsuz | Elemeye yeter — ürünün filtre matrisi özelliğiyle mimari çakışma |
| MapLibre + GraphHopper | Vendor-neutral, Apache-2.0, istek-anında farklı ağırlıklandırma yapabiliyor | Valhalla'ya göre daha az native isochrone/yükseklik desteği | Orta — geçerli bir yedek, adapter pattern sayesinde geçiş görece ucuz |
| MapLibre + Valhalla | Vendor-neutral render; her isteğe dinamik costing parametreleri (`bicycle_type`, `use_hills`, `walkway_factor` vb.) — filtre matrisi doğrudan Valhalla costing JSON'una maplenir; native isochrone + yükseklik desteği; Apache-2.0, self-hosted Docker | Kendi altyapını (Docker) işletmen gerekiyor | Orta — self-host operasyon yükü var ama SKU bazlı ücret riski yok |

## Karar

**MapLibre** (harita render) **+ Valhalla** (rota motoru, self-hosted Docker).
`RoutingPort`/`MapPort` arkasında Ports & Adapters ile sarmalanıyor — vendor değişimi
(ör. GraphHopper'a geçiş) tek dosya (adapter implementasyonu) değiştirmek olacak
şekilde tasarlandı.

## Sonuçlar

- **Olumlu:** Öngörülebilir maliyet (self-host, SKU riski yok), filtre matrisi
  mimarisiyle birebir uyum, vendor lock-in yok.
- **Olumsuz / kabul edilen borç:** Valhalla'yı ve tile sunucusunu (MapTiler →
  Protomaps) işletme/güncelleme sorumluluğu bize ait. Türkiye extract'i büyük — Ç4'te
  ölçülen ilk graf inşası ~30 dakika sürdü, periyodik güncelleme gerekecek.
  `gis-ops/docker-valhalla` (orijinal plan) arşivlendi, upstream'e taşındı
  (`ghcr.io/valhalla/valhalla-scripted`) — Ç4'te güncel image adına geçildi.
- **Geri alma maliyeti:** Orta-yüksek — `RoutingPort` arkasında adapter değişimi
  (ör. GraphHopper'a) görece izole ve ucuz, ama harita render katmanı (MapLibre →
  native Google Maps SDK) UI'a daha derin bağlı, o kısmın maliyeti yüksek.

## Yeniden değerlendirme tetikleyicisi

Self-host Valhalla + tile operasyon yükü (bakım, güncelleme, ölçekte sunucu maliyeti)
Google Maps Platform'un SKU bazlı maliyetini aşarsa, **veya** POI/geocoding kalitesi
(Nominatim/Overpass) kullanıcı deneyimini gözle görülür şekilde bozarsa.
