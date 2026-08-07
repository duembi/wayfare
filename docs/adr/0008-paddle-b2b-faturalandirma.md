# ADR-0008: Paddle — sadece B2B işletme paneli faturalandırması (web)

- **Durum:** Kabul edildi
- **Tarih:** 2026-08-05
- **Kapı tipi:** Tek yönlü (ödeme sağlayıcı entegrasyonu)
- **Karar veren:** Emre

## Bağlam

ADR-0007 iki ödeme akışını çözdü: (A) kullanıcı→uygulama IAP → RevenueCat,
(B) platform→rota çizen marketplace payout → iyzico Pazaryeri. Sonrasında **Paddle**
kullanma talebi geldi. Araştırma sonucu Paddle'ın bu iki akıştan hiçbirine doğru
oturmadığı ortaya çıktı:

**Paddle marketplace/payout için uygun değil.** Paddle'ın kendi destek dokümanı açıkça
şunu söylüyor: *"Üçüncü taraf satıcıların işlem yaptığı bir marketplace işletiyorsan,
Paddle yanlış araç."* Rota çizen kullanıcıya otomatik payout — tam olarak bu senaryo.

**Paddle mobil IAP'te App Store riski taşıyor.** Paddle'ın mobil çözümü, uygulama içinden
Paddle'ın web checkout'una yönlendirme yapıyor. Apple'ın kuralı bunu yalnızca **ABD**
pazarında (yasal bir kararla) ve **AB'de** DMA kapsamında *native* entegrasyon şartıyla
serbest bırakıyor. Türkiye ikisi de değil — Türkiye'de yayınlanan bir uygulamada dijital
ürünü Paddle üzerinden sattırmak, App Store Guideline 3.1.1'e takılıp red alma riski
taşır.

**Paddle'ın gerçekten güçlü olduğu yer:** Merchant of Record modeli — vergi/KDV uyumu,
chargeback yönetimi, uyumluluk Paddle üzerinde. Ve kritik: **Türkiye'yi satıcı ülke
olarak destekliyor** (Stripe desteklemiyor). Bu güç web tabanlı SaaS/B2B faturalandırma
için tasarlanmış, mobil IAP veya marketplace payout için değil.

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi |
|---|---|---|
| Paddle'ı marketplace payout'ta kullan | Tek sağlayıcı hayali | Paddle'ın kendi kısıtına aykırı; desteklenmeyen kullanım |
| Paddle'ı mobil IAP'te kullan | Tek sağlayıcı hayali | Türkiye'de App Store red riski |
| **Paddle'ı sadece B2B web faturalandırmada kullan** | Doğru araç doğru işte; Türkiye'yi destekliyor, Stripe desteklemiyor | Üçüncü bir sağlayıcı — üç ayrı entegrasyon |
| B2B için de iyzico kullan | Tek sağlayıcı (iyzico her şeyi yapar) | Paddle'ın MoR/vergi otomasyonu kaybedilir; iyzico B2B SaaS abonelik yönetimi için optimize değil |

## Karar

**Paddle, sadece Faz 6/7'deki web tabanlı işletme paneli faturalandırması için
kullanılır.** Bu, reklam veren işletmelerin platforma ödeme yaptığı B2B akıştır —
mobil uygulama içinde değil, ayrı bir web panelde gerçekleşir.

Güncel ödeme mimarisi üç akış, üç sağlayıcı:

| Akış | Yön | Yüzey | Sağlayıcı |
|---|---|---|---|
| A | Kullanıcı → uygulama (IAP/abonelik) | Mobil | RevenueCat (ADR-0007) |
| B | Platform → rota çizen (marketplace payout) | Sunucu | iyzico Pazaryeri (ADR-0007) |
| **C** | **İşletme → platform (reklam faturalandırma)** | **Web paneli** | **Paddle** |

C akışı, B akışıyla **karıştırılmamalı**: B'de platform parayı topluyor ve üçüncü tarafa
(rota çizen) dağıtıyor — marketplace. C'de platform kendi ürününü (reklam yeri) doğrudan
satıyor — klasik SaaS/MoR satışı. Paddle ikincisi için var, birincisi için değil.

## Sonuçlar

- **Olumlu:** Her akış kendi doğru aracıyla çözülüyor. Paddle'ın Türkiye desteği,
  B2B faturalandırmada Stripe'ın bıraktığı boşluğu dolduruyor.
- **Olumsuz / kabul edilen borç:** Üç ayrı ödeme sağlayıcı entegrasyonu (RevenueCat +
  iyzico + Paddle) — üç ayrı webhook doğrulama, üç ayrı test yüzeyi, üç ayrı KYC/hesap
  süreci. Bu, tek sağlayıcıya kıyasla operasyonel yük artırır ama Türkiye'nin ödeme
  ekosistemi parçalı olduğu için kaçınılmaz.
- **Geri alma maliyeti:** Orta — C akışı diğer ikisinden izole, sadece web paneline
  dokunuyor. `PaymentPort` soyutlaması burada da geçerli.

## Uygulama kuralları

1. Paddle SDK/entegrasyonu sadece `apps/web` (Faz 7) kapsamında, mobil uygulamaya
   hiçbir Paddle bağımlılığı girmez.
2. Paddle checkout'u işletme kullanıcıları için, RevenueCat/App Store/Play Store
   kuralları tüketici (route çizen/gezen) kullanıcılar için geçerliliğini korur.
3. Webhook imzaları doğrulanır, event ID'leri idempotent saklanır (RevenueCat ve
   iyzico'da olduğu gibi).
4. Bu üç akışın hiçbiri birbirinin yerine geçmez; kod incelemesinde bu sınırın
   ihlal edilmediği kontrol edilir (`security-auditor` alt ajanı).

## Yeniden değerlendirme tetikleyicisi

- Apple/Google'ın Türkiye'yi de kapsayan bir dış ödeme (external link) istisnası
  getirmesi durumunda mobil IAP tarafında Paddle yeniden değerlendirilebilir
- Paddle'ın marketplace/split-payment ürünü çıkarması durumunda B akışı için
  yeniden değerlendirilebilir (şu an yok)
- İşletme paneli hacmi büyüyüp Paddle'ın komisyon yapısı uygunsuz hale gelirse
