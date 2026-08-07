# ADR-0007: Ödeme mimarisi — Stripe yerine RevenueCat + iyzico Pazaryeri

- **Durum:** Kabul edildi
- **Tarih:** 2026-08-05
- **Kapı tipi:** Tek yönlü (geri alınamaz — ödeme sağlayıcı entegrasyonu)
- **Karar veren:** Emre

## Bağlam

`01_MIMARI_VE_TEKNOLOJI.md`'nin ilk sürümü Faz 6 ödeme mimarisi için **Stripe Connect
Express** öneriyordu. Bu çalışmaz: **Stripe'ın desteklediği ülke listesinde Türkiye yok.**
Türkiye merkezli bir işletme/birey Stripe hesabı açamaz (yurt dışında şirket kurma gibi
dolambaçlı yollar hariç, bu projenin kapsamı dışında).

Ayrıca orijinal ürün dokümanında **iki farklı para akışı** karışık şekilde tarif
ediliyordu: (1) kullanıcının uygulama içinde harcama yapması ve (2) platformun rota
çizen kullanıcıya/işletmeye ödeme yapması. Bunlar mimari olarak tamamen farklı problemler
ve tek bir sağlayıcıyla çözülemez.

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|
| Stripe Connect Express | İyi dokümante, tek sağlayıcı | **Türkiye'de çalışmıyor** — eleme sebebi | — |
| Sadece RevenueCat (her ikisi için) | Tek entegrasyon | Marketplace/payout için tasarlanmamış; üçüncü tarafa (rota çizen) ödeme yapamaz | — |
| **RevenueCat + iyzico Pazaryeri (ikisi birden, ayrı akışlar)** | Her akış kendi doğru aracıyla çözülüyor; Türkiye'de ikisi de çalışır | İki entegrasyon, iki test yüzeyi | Orta |
| Sadece iyzico (her ikisi için) | Tek sağlayıcı | IAP/abonelik için Apple/Google'ın kendi kurallarını (App Store %30 komisyonu, dış ödeme yasağı) bypass edemez — Apple/Google IAP zorunlu kılıyor | — |

## Karar

İki ayrı akış, iki ayrı sağlayıcı:

### A. Kullanıcı → uygulama (IAP/abonelik, v1'de yok, ileride olursa)
**RevenueCat** (`purchases_flutter`). Kendisi ödeme almaz — Apple StoreKit ve Google Play
Billing'i sarmalar, receipt doğrulama + entitlement yönetimini kolaylaştırır. Apple ve
Google, TL'yi kendi sistemlerinde zaten işliyor; Stripe'ın Türkiye'de olmaması bu akışı
etkilemez çünkü RevenueCat'in Stripe entegrasyonu sadece *web* aboneliği içindir ve
v1 mobil-only.

### B. Platform → rota çizen / işletme (marketplace payout, Faz 6)
**iyzico Pazaryeri** (Alt Üye İşyeri REST API). Son kullanıcı öder → para iyzico'ya gelir
→ iyzico platform komisyonunu ayırıp kalanı `subMerchantKey` ile tanımlı alt üyeye
(rota çizen) otomatik aktarır. **Bireysel** alt üye tipini destekliyor — kritik, çünkü
rota çizen kullanıcıların çoğu şirket değil birey olacak.

**Yedek:** PayTR Pazaryeri — benzer alt üye + split payment yeteneği, iyzico'dan daha az
dokümante ama geçerli bir alternatif. Sağlayıcı seçimi `PaymentPort` arkasında izole
olduğu için geçiş maliyeti düşük.

Her iki sağlayıcının da resmi Flutter SDK'sı yok; ikisi de REST API ve `dio` ile
`packages/adapters` altında sarmalanacak.

## Sonuçlar

- **Olumlu:** Her akış Türkiye'de fiilen çalışan, doğru amaç için tasarlanmış bir
  sağlayıcıyla çözülüyor. RevenueCat + iyzico, App Store/Play Store kurallarını da
  (IAP zorunluluğu) doğal olarak karşılıyor.
- **Olumsuz / kabul edilen borç:** Tek sağlayıcı yerine iki entegrasyon — iki ayrı test
  yüzeyi, iki ayrı webhook/callback doğrulama akışı.
- **Geri alma maliyeti:** Yüksek — ödeme sağlayıcı değişimi müşteri/hesap taşıma
  gerektirir. `PaymentPort`/`PurchasePort` soyutlaması bunu tek dosyaya indirger ama
  sağlayıcı tarafındaki hesap/KYC süreci tekrar baştan yapılır.

## Uygulama kuralları

1. `purchases_flutter` (RevenueCat) SADECE kullanıcı→uygulama IAP için kullanılır.
   Rota çizene ödeme için asla kullanılmaz.
2. Marketplace payout mantığı `packages/core/lib/ports/payment_port.dart` arkasında
   soyutlanır; ilk implementasyon iyzico, ihtiyaç olursa PayTR'a geçiş tek dosya.
3. Kart verisi hiçbir zaman uygulamadan/sunucudan geçmez — iyzico'nun hosted checkout'u
   veya RevenueCat'in native satın alma ekranı kullanılır. PCI DSS SAQ-A kapsamında kal.
4. Marketplace payout mimarisi bir **çift girişli defter** (double-entry ledger) üzerine
   kurulur — bkz. `01_MIMARI_VE_TEKNOLOJI.md` §5.1. `users.balance` gibi tek sütun asla.
5. Webhook/callback imzaları doğrulanır, event ID'leri idempotent saklanır.

## Yeniden değerlendirme tetikleyicisi

- iyzico'nun komisyon oranları veya Bireysel alt üye desteği değişirse
- Stripe Türkiye'yi desteklenen ülke listesine eklerse (izlenmeye değer ama beklenmiyor)
- Marketplace hacmi PayTR'ın daha uygun olduğu bir noktaya gelirse (komisyon karşılaştırması)

## Not — Paddle (bkz. ADR-0008)

Bu ADR'den sonra üçüncü bir ödeme kaygısı ortaya çıktı: Faz 6/7'deki **web tabanlı
işletme paneli** (reklam veren işletmelerin ödeme yaptığı B2B akış). Bunun için
**Paddle** seçildi — ayrıntı ve gerekçe `0008-paddle-b2b-faturalandirma.md`'de. Bu üçüncü
akış, buradaki A ve B akışlarını **değiştirmez**; RevenueCat ve iyzico kararı aynen
geçerli.
