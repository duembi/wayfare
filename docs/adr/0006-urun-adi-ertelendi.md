# ADR-0006: Ürün adı kararı canlıya çıkışa ertelendi

- **Durum:** Kabul edildi
- **Tarih:** 2026-07-30
- **Kapı tipi:** Çift yönlü (görünen ad için) / **Tek yönlü** (bundle ID için)
- **Karar veren:** Emre

## Bağlam

Projenin ilk çalışma adı "Trip Advisor" idi; Tripadvisor LLC'nin tescilli markası
olduğu için kullanılamaz. Alternatif adaylar tarandı ve hepsi elendi. Faz 0'ı isim
kararı için bloklamak istemiyoruz.

## Elenen adaylar ve gerekçeleri

| Aday | Ret sebebi |
|---|---|
| **Trip Advisor** | Tripadvisor LLC tescilli markası. Store'a gönderilemez, domain alınamaz, public repo takedown alabilir |
| **Triping** | İngilizce'de tek ünsüz kuralı gereği "TRAY-ping" okunur. Doğru yazımı "tripping" = tökezlemek / uyuşturucu etkisinde — **yürüyüş uygulaması için felaket çağrışım**. Otomatik düzeltme ve App Store aramasıyla kalıcı savaş. `Trip*` alanı aşırı kalabalık (Tripadvisor, TripIt, Trip.com, Tripsy) |
| **Pathway** | **PathAway** (pathaway.com) — aynı kategoride var olan outdoor navigasyon + rota planlama uygulaması, **sesli okunuşu birebir aynı**. Ayrıca marka spektrumunda "tanımlayıcı" katman = en zayıf korunabilirlik (tescil zor, alınsa bile rakip engellenemez). Sağlık/eğitim alanlarında kelime aşırı kullanımda. `Footpath`, `Pathfinder` de aynı alanda |
| **Goodway** | **Goodway Group, Inc.** — dijital reklam/pazarlama şirketi; `GG GOODWAY GROUP` markası (2024) reklam ve internet pazarlaması hizmetlerini kapsıyor. Uygulamanın gelir modeli işletme reklamı olduğu için **tam çakışma sınıfında (Nice 35)**. Goodway Corporation'ın TTAB itiraz geçmişi var. Ayrıca `[Sıfat]way` kalıbı perakende/lojistik markası sinyali veriyor (Safeway, Bestway, Speedway) |
| **Seyyah** | Kültürel uyum mükemmel (Evliya Çelebi / Seyahatnâme = tarihteki ilk kitle-kaynaklı gezi rehberi), ancak App Store'da kategori dolu: **Seyyah Travel Guide for Turkey** (81 ilde kullanıcı içerikli gezi rehberi + mekan ekleme + puan sistemi — bu ürünün Faz 2/Faz 4 tarifi), **Seyyah** (Bible Society, 100 m yakındaki mekandan bildirim), Seyyah eSIM, MEB Seyyah, Seyyah Ayakkabı, `Seyyah Mobile` geliştirici hesabı, `Rotasız Seyyah` blogu. Türkiye/Arap pazarlarında tanımlayıcı (zayıf marka); global pazarda keyfî (güçlü) — asimetri var ama zayıf olduğu yerde rakip oturuyor |

## Karar

Ürün adı kararı **canlıya çıkışa** ertelendi. Geliştirme boyunca `Wayfare` kod adı
kullanılacak; kullanıcıya görünen hiçbir yerde geçmeyecek.

**Kritik kısıt:** Görünen ad (display name) serbestçe değiştirilebilir, ancak
**bundle identifier / applicationId ilk store yayınından sonra asla değiştirilemez.**
Değiştirmek yeni bir uygulama listesi açmak, tüm yorum/indirme/sıralamayı kaybetmek
demektir. Bu nedenle bundle ID **ürün adından bağımsız, nötr bir reverse-DNS** olarak
belirlenir.

## Sonuçlar

- **Olumlu:** Faz 0 isim kararı beklemeden başlar. İsim araştırması için zaman kalır.
- **Olumsuz:** Marka kimliği (logo, renk, ton) Faz 5'e kadar netleşmez; design system
  bu belirsizliği taşıyacak şekilde **marka-nötr token'larla** kurulmalı.
- **Geri alma maliyeti:** Görünen ad için sıfır (ARB'de tek satır). Bundle ID için
  sonsuz — bu yüzden nötr seçiliyor.

## Uygulama kuralları

1. Bundle ID / applicationId ürün adını içermez. Örn: `com.<soyad>dev.routes`
2. Görünen ad `lib/l10n/app_*.arb` içinde `appName` anahtarı olarak durur
3. Kodun hiçbir yerinde ürün adı string olarak hardcode edilmez
4. Repo adı, Supabase proje adı, deep link scheme'i de nötr tutulur
5. Design system token'ları marka-nötr; logo placeholder olarak kalır

## Yeniden değerlendirme tetikleyicisi

Faz 4 tamamlandığında (beta öncesi). O noktada seçilen aday için şunlar
**birlikte** yapılır:

- TÜRKPATENT + EUIPO/USPTO taraması (Nice sınıf 9, 35, 39, 42 — **35 reklam modeli
  nedeniyle atlanmamalı**)
- App Store + Play Store'da **sesli-benzer** isim taraması
  (PathAway/Pathway çakışması bu yöntemle yakalandı)
- `.com` ve `.app` domain + sosyal handle müsaitliği
- Anadili İngilizce olan birine sesli okutma testi
- Hedef pazar dillerinde (İspanyolca, Almanca, Fransızca) argo/olumsuz anlam kontrolü

**Marka gücü spektrumu — hedef "çağrıştırıcı" katman:**
jenerik → tanımlayıcı → **çağrıştırıcı ✅** → keyfî → uydurma
