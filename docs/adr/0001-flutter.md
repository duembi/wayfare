# ADR-0001: Flutter (Native ve React Native yerine)

- **Durum:** Kabul edildi
- **Tarih:** 2026-07-30
- **Kapı tipi:** Tek yönlü (geri alınamaz)
- **Karar veren:** Emre

## Bağlam

Solo geliştirici, mobil-only v1, harita ağırlıklı bir uygulama. Doğru soru "hangi
framework daha iyi" değil, "bu uygulamanın darboğazı nerede": (1) harita üstünde
sürekli yeniden çizilen custom overlay (rota çizgisi, POI pin'leri, konum), (2) arka
planda konum + sensör toplama, (3) liste/feed scroll performansı.

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|
| Native (Swift + Kotlin) | En iyi render/animasyon/sensör erişimi; en küçük binary; en olgun harita ekosistemi | Solo geliştirici için iki ayrı kod tabanı = ~2× geliştirme maliyeti; iki dil, iki IDE, iki build sistemi | Çok yüksek — senkron tutmak solo bir projede en garantili bitmeme sebebi |
| React Native | Tek kod tabanı; RN Web, Flutter Web'den daha olgun (web hedefi varsa avantaj); JS/TS bilgisi varsa hız | Harita native bir *view*'dur, JS tarafındaki overlay'leri onunla 60fps'te senkronize etmek klasik bir acı noktası — projenin ana darboğazıyla doğrudan çakışıyor | Orta-yüksek — harita-ağırlıklı bir app için köprü mimarisi ekstra mühendislik ister |
| Flutter | Kendi rasterizer'ı (Impeller) ile native'e yakın render kontrolü — harita overlay'i "platformun ne yapacağını umut etmek" değil "ne olacağını bilmek"; tek kod tabanı (1×); statik tipli Dart, bilgisayar mühendisi için ~3 günde öğrenilir; tek build/debug deneyimi | Sensör/arka plan erişimi plugin katmanı üzerinden (bazen platform channel gerekir); Flutter Web SEO açısından zayıf (web hedefi olursa) | Orta — plugin ekosistemine bağımlılık, versiyon pinleme disiplini gerektirir |

## Karar

**Flutter 3.44.x / Dart 3.12.** Render kontrolü (kendi rasterizer, harita overlay için
kritik), solo geliştirici için tek kod tabanı, statik tip güvenliği.

⚠️ Flutter 3.44'te Material ve Cupertino çekirdekten ayrılıp bağımsız paketlere
taşınıyor — bu yüzden `pubspec.yaml`'da kesin sürüm pinlenir (caret kullanılmaz, FVM
ile yönetilir) ve `design_system` Material widget'larını doğrudan re-export etmez,
kendi `Wf*` sarmalayıcıları üzerinden geçirir (bkz. CLAUDE.md §3, `packages/design_system`).

## Sonuçlar

- **Olumlu:** Tek kod tabanı, hızlı geliştirme, harita overlay için native'e yakın
  render performansı.
- **Olumsuz / kabul edilen borç:** Flutter 3.44'ün Material/Cupertino ayrışması
  migration riski taşıyor; web hedefi gerekirse Flutter Web SEO açısından React
  Native Web'e göre daha zayıf (bkz. ADR gerektirebilecek ayrı bir "web stratejisi"
  kararı, Faz 7).
- **Geri alma maliyeti:** Çok yüksek — tüm UI katmanı ve platform entegrasyonları
  yeniden yazılır.

## Yeniden değerlendirme tetikleyicisi

Ürün product-market fit bulup ekip büyürse **ve** performans darboğazı belirli bir
modülde (ör. harita render) ölçülebilir şekilde native gerektirirse, sadece o modül
için native'e geçiş (tüm uygulama değil) değerlendirilir.
