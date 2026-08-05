# Yönetici Özeti ve Yol Haritası

> **Hazırlayan:** Senior Mobile Architect / Tech Lead danışmanlığı
> **Tarih:** 30 Temmuz 2026
> **Bağlam:** Portfolyo/PoC öncelikli, ticarileşme sonra. v1 = sadece iOS + Android.
> **Girdi:** `TRIP ADVISOR.pdf` (kullanıcı tarafından yazılmış ürün vizyonu)

---

## 0. Önce şunu konuşmamız lazım: İsim

**"Trip Advisor", Tripadvisor LLC'ye ait tescilli bir markadır.** Bu isimle:

- App Store / Google Play'e uygulama gönderemezsin (marka ihlali şikayetiyle kaldırılır),
- Domain alamazsın, şirket kuramazsın,
- Public bir GitHub reposu bile takedown alabilir.

Bu bir "sonra hallederiz" maddesi değil. Çünkü isim; paket adı (`com.x.y`), bundle
identifier, Supabase proje adı, repo adı, deep link scheme'i ve design system'ın her
yerine gömülür.

**Aksiyon:** Bu dokümanda projeye **`WAYFARE`** kod adıyla hitap ediyorum.

> **GÜNCELLEME (30.07.2026):** İsim kararı bilinçli olarak **canlıya çıkışa ertelendi**
> (bkz. `docs/adr/0006-urun-adi-ertelendi.md`). Taranan ve elenen adaylar:
> *Triping* (İngilizce'de "tripping" = tökezlemek / uyuşturucu etkisinde; ayrıca tek
> ünsüz kuralı yüzünden "TRAY-ping" okunur),
> *Pathway* (**PathAway** ile aynı kategoride sesli çakışma + marka spektrumunda
> "tanımlayıcı" katman = en zayıf korunabilirlik),
> *Goodway* (**Goodway Group, Inc.**'in reklam hizmetleri markası — uygulamanın gelir
> modelinin tam sınıfı),
> *Seyyah* (App Store'da kategori dolu; özellikle **Seyyah Travel Guide for Turkey**
> kullanıcı içerikli gezi rehberi + puan sistemi olarak doğrudan rakip).
>
> **Tek kalıcı kısıt:** Görünen ad (display name) her zaman değiştirilebilir, ancak
> **bundle ID / applicationId ilk store yayınından sonra ASLA değişmez** — değiştirmek
> yeni bir uygulama listesi açmak, tüm yorum/indirme/sıralamayı kaybetmek demektir.
> Bu yüzden bundle ID ürün adından bağımsız, nötr bir reverse-DNS olarak seçilir.

---

## 1. Executive Summary

### Ürünün özü nedir?

Dokümanını okuduğumda gördüğüm şey **"rota" nesnesi etrafında dönen bir sosyal keşif
ağı**. Navigasyon uygulaması değil — Google Maps'le yarışmıyorsun. Instagram'ın "rota"
versiyonusun. Bu ayrım kritik, çünkü:

- Navigasyon uygulaması olsaydın rekabet ölümcül olurdu (Google 20 yıldır bunu yapıyor).
- Sosyal keşif ağı olarak rakibin AllTrails, Komoot, Polarsteps ve Strava'nın segment
  özelliği. Bunların hiçbiri "şehir içi kültürel/moda/sanat rotası + çok modlu ulaşım
  + yerel işletme entegrasyonu" üçlüsünü birlikte yapmıyor. **Boşluk gerçek.**

Bunun mimari sonucu şu: **Navigasyon kalitesi "yeterince iyi" olmalı, keşif ve içerik
kalitesi "mükemmel" olmalı.** Bütçeni ve zamanını buna göre böl. v1'de turn-by-turn
navigasyonu Valhalla'ya delege et, sen ranking algoritmasına ve rota çizim UX'ine
yatırım yap.

### Nereden başlamalısın? — Tek cümlelik cevap

> **Auth + haritada rota çiz + kaydet + başkasının rotasını gör.** Bu dört şey çalışan
> tek bir dikey dilim ("walking skeleton") olarak bitene kadar başka hiçbir şeye dokunma.

Dokümanında ~22 özellik var. Bunlar 3 ayrı ürünlük iş: (1) sosyal rota ağı,
(2) navigasyon motoru, (3) reklam/ödeme marketplace'i. Üçünü paralel başlatırsan
hiçbiri bitmez. Bu, ilk uçtan uca projelerin **en yaygın ölüm sebebi**.

### Kararların özeti (gerekçeler `01_MIMARI_VE_TEKNOLOJI.md`'de)

| Alan | Karar | Tek cümlelik gerekçe |
|---|---|---|
| İstemci | **Flutter 3.44.x / Dart 3.12** | Harita üstü custom overlay + 60/120fps animasyon + tek kod tabanı; Impeller artık Android'de varsayılan |
| State | **Riverpod 3.x** | 3.0 ile gelen offline persistence + otomatik retry, mobil ağ koşulları için birebir |
| Lokal DB | **Drift (SQLite) + SQLCipher** | Isar ve Hive terk edildi (bakımsız); Drift tek güvenli seçim |
| Backend | **Supabase (Postgres/PostGIS)** + ayrı Dockerize FastAPI servisi | PostGIS tek başına Firebase'i eliyor; ağır iş Edge Function'a sığmaz |
| Harita | **MapLibre + MapTiler/Protomaps tile** | Google'ın 2026 SKU-bazlı fiyatlaması küresel bir app için sürdürülemez; vendor lock-in yok |
| Rota motoru | **Valhalla (self-hosted, Docker)** | İstek-anında dinamik costing = senin filtre matrisinin (doğa/kültür × yürüyerek/bisiklet) tam karşılığı |
| Ödeme | **v1'de YOK.** Sonra Stripe Connect Express | Saklı bakiyeli cüzdan Türkiye'de e-para lisansı riski (6493 s.K.); PoC'de gerçek para tutma |
| Git | **Trunk-based + kısa ömürlü branch** | Solo geliştirici için GitFlow saf tören; feature flag daha ucuz |
| Mimari | **Feature-first Clean Architecture (hafif)** | Katman-first klasörleme solo projede navigasyon cehennemi yaratır |

### Bütçe gerçekliği (PoC fazı, aylık)

| Kalem | Maliyet |
|---|---|
| Supabase Free (500MB DB, 50k MAU, 5GB egress) | $0 |
| MapTiler Free / kendi Protomaps tile'ın | $0 |
| Valhalla — kendi makinende Docker | $0 |
| Apple Developer Program | $99/yıl |
| Google Play Developer | $25 (tek sefer) |
| Sentry Developer | $0 |
| GitHub Actions (public repo) | $0 |
| **Toplam PoC** | **~$10/ay amortize** |

Beta'ya çıkarken (Supabase Pro $25 + Fly.io ~$15 + tile ~$20) ≈ **$60–80/ay**.

### Zaman çizelgesi (solo, haftada ~20 saat)

| Faz | Süre | Çıktı |
|---|---|---|
| **Faz 0** — Temel | 2 hafta | Monorepo, CI, design system iskeleti, ilk 5 ADR |
| **Faz 1** — Walking skeleton | 5 hafta | Login → haritada rota çiz → kaydet → listede gör |
| **Faz 2** — Keşif & sosyal sinyal | 5 hafta | Filtreler, yıldız, yorum, ranking, profil |
| **Faz 3** — Navigasyon | 4 hafta | Valhalla entegrasyonu, sesli yönlendirme, arka plan konum |
| **Faz 4** — Sosyal graf | 4 hafta | Takip, akış, rota fotoğrafları, moderasyon |
| **Faz 5** — AI rota üretimi | 4 hafta | OSM POI → kümeleme → TSP → Valhalla snap → LLM anlatı |
| **Faz 6** — Ticarileşme | ertelendi | Cüzdan, reklam, işletme paneli (hukuki danışmanlık sonrası) |
| **Faz 7** — Platform genişleme | ertelendi | Web, Wear OS, CarPlay/Android Auto |

**Faz 0–3 = ~4 ay = gösterilebilir, indirilebilir, gerçek bir ürün.** Portfolyo hedefin
için buraya kadar yeter.

---

## 2. Dokümanının analizi

### 2.1 Özellik envanteri ve MoSCoW sınıflandırması

| # | Dokümandaki özellik | Sınıf | Faz | Not |
|---|---|---|---|---|
| 1 | Kullanıcı login | Must | 1 | Supabase Auth, OAuth + email |
| 2 | Harita üzerinden rota çizme | Must | 1 | **Ürünün kalbi.** Buraya en çok zamanı ayır |
| 3 | Rota kaydetme / listeleme | Must | 1 | PostGIS LineString |
| 4 | Rota yıldızlama | Must | 2 | Trigger'lı denormalize sayaç |
| 5 | Yıldız alanın üstte çıkması | Must | 2 | **Naif sıralama yapma** — §2.2 (01 dosyası) |
| 6 | Kullanıcının diğer rotaları | Must | 2 | Profil sayfası |
| 7 | Rota yorumları | Must | 2 | Moderasyon şart |
| 8 | Filtreler (kategori × ulaşım modu) | Must | 2 | Valhalla costing'e birebir maplenir |
| 9 | Rota metrikleri (km, süre, yoğunluk) | Must | 2 | Çoğu PostGIS generated column |
| 10 | Sesli navigasyon | Should | 3 | Valhalla zaten manevra metni üretiyor + TTS |
| 11 | Arkadaş takip etme | Should | 4 | Klasik sosyal graf |
| 12 | Takip edilenlerin rotaları/foto/video | Should | 4 | Feed + Supabase Storage |
| 13 | Rota üzerinde tavsiyeler (POI) | Should | 4–5 | OSM + editoryal + partner |
| 14 | AI ile otomatik popüler rota üretimi | Should | 5 | Soğuk başlangıç çözümü — akıllı fikir |
| 15 | AI kişiselleştirme + bildirim | Could | 5 | pgvector ile içerik-bazlı başla |
| 16 | Kullanıcı eklediği ikaz levhaları | Could | 5 | Waze-vari; moderasyon yükü ağır |
| 17 | İşletme iş birliği / reklam | Could | 6 | Ayrı B2B ürünü aslında |
| 18 | Uygulama içi cüzdan + bakiye | Won't (v1) | 6 | **Hukuki risk** |
| 19 | Rota yürürken pop-up reklam | **Won't** | — | **UX + güvenlik hatası.** Alternatifi 01 dosyası §7.5'te |
| 20 | Telefon dik → sokak görünümü | Won't (v1) | 7 | Senin kararınla ertelendi. Doğru karar |
| 21 | Akıllı saat | Won't (v1) | 7 | |
| 22 | Araç navigasyonu (CarPlay/AA) | Won't (v1) | 7 | Apple/Google ayrı onay süreci |
| 23 | Bakanlık ile metre başına bağış | Fikir | — | Fraud teşviki yaratır; teknik karşılığı 01 §5.3'te |

### 2.2 Dokümanın güçlü yanları

Bunları özellikle belirtmek istiyorum çünkü ürün içgüdün iyi:

1. **Soğuk başlangıç problemini kendin fark etmişsin** ("ilk başta yeterince user
   olmadığı için ai ile..."). Çoğu ilk kez ürün yazan bunu görmez, uygulamayı boş bir
   feed'le launch eder ve batar.
2. **İki taraflı pazar mantığını kurmuşsun** (rota çizen kazanır → daha çok rota →
   daha çok kullanıcı → işletme reklamı → rota çizen daha çok kazanır). Doğru flywheel.
3. **"Çok sade olacak" demişsin.** Bu, özellik listenle çelişiyor ama niyet doğru.
   Bu çelişkiyi fazlama ile çözdüm.
4. **Neden'ini yazmışsın.** "Yeni bir şehre gittiğimde nereyi gezeceğimi bilmiyorum."
   Gerçek, yaşanmış bir problem. En iyi ürünler böyle başlar.

### 2.3 Dokümanda eksik olan 12 şey

Bunlar seni kod yazarken değil, **launch'ta veya sonrasında** vuracak şeyler:

| # | Eksik | Neden kritik | Ne zaman ele al |
|---|---|---|---|
| 1 | **Marka/isim hukuku** | Store'a giremezsin | Beta öncesi (ADR-0006) |
| 2 | **İçerik moderasyonu** | Apple Guideline 1.2: UGC içeren app'lerde filtreleme + raporlama + engelleme + 24 saatte müdahale **zorunlu**. Yoksa reddedilirsin | Faz 4'ten önce |
| 3 | **Offline harita** | Yurtdışına giden turistin datası yok. Senin *birincil* kullanım senaryon bu. Muhtemelen en büyük farklılaştırıcın | Faz 3 |
| 4 | **Erişilebilirlik verisi** | OSM'de tekerlekli sandalye/yüzey/eğim verisi var. "Engelli erişimine uygun rota" = kimsenin iyi yapmadığı gerçek bir niş | Faz 2 |
| 5 | **GPX import/export** | Outdoor kitlesi için pazarlık konusu değil | Faz 3 |
| 6 | **Şehir şehir launch stratejisi** | "Dünyanın her noktası" bir v3 ifadesi. Tek şehirde derinleş, sonra çoğalt | Ürün kararı |
| 7 | **KVKK/GDPR + konum mahremiyeti** | Rota izleri ev adresini ifşa eder. Teknik çözüm 01 §6.2'de | Faz 1 |
| 8 | **i18n** | Küresel app; l10n'u sonradan takmak acı verir. İlk commit'ten ARB kullan | Faz 0 |
| 9 | **Observability** | Sentry olmadan release crash'ini asla bulamazsın | Faz 0 |
| 10 | **North Star metriği** | Önerim: *aktif kullanıcı başına aylık tamamlanan rota*. Kod yazmadan önce tanımla | Faz 0 |
| 11 | **Güvenlik/sorumluluk** | Yayaya gece ıssız yol öneren app hukuki risk taşır. Disclaimer + mod-bazlı yol filtresi | Faz 3 |
| 12 | **OSM lisansı (ODbL)** | Türev veri yayınlarsan share-alike yükümlülüğü + atıf zorunluluğu | Faz 1 |

---

## 3. Sonraki adım

Devamı `01_MIMARI_VE_TEKNOLOJI.md` — 7 başlığın tamamının trade-off'lu teknik analizi.

Kod yazmaya başlamak için `02_PROJE_BASLATMA_PROMPTU.md` ve `CLAUDE.md`.
