---
status: "Kabul edildi"
date: 2026-09-04
decision-makers: Claude (Emre'nin "auto mod" yetkisiyle, gece boyunca)
consulted: —
informed: Emre (sabah)
---

# ADR-0010: AI rota anlatısı için LLM sağlayıcısı — Anthropic Claude (Haiku)

- **Durum:** Geçersiz (ADR-0012 ile değiştirildi, 2026-09-05 — Emre'nin
  elinde Anthropic değil Google Gemini anahtarı olduğu ortaya çıktı, bkz.
  ADR-0010 > Yeniden değerlendirme tetikleyicisi madde 1)
- **Tarih:** 2026-09-04
- **Kapı tipi:** Çift yönlü (tek bir Edge Function'ın arkasında izole, sağlayıcı değişimi tek dosya)
- **Karar veren:** Claude (Emre'nin gece boyu "izin isteme, sen karar ver" yetkisiyle)

## Özet (Y-Statement)

**Faz 5 Sprint 5.4'ün** (AI taslak rotalara başlık/açıklama/geçiş cümlesi/ipucu
yazdırma) bağlamında, **düşük hacimli, toplu/offline, Türkçe metin üretimi**
ihtiyacıyla karşı karşıyayken, **Anthropic Claude API'sini (Haiku modeli)**
seçtik; **OpenAI ve Google Gemini'yi** eledik — **ikisi de teknik olarak
uygunken, bu projenin tüm geliştirme sürecinin ZATEN Anthropic'in kendi aracıyla
(Claude Code) yürütülmesi ve maliyetin üç sağlayıcıda da ihmal edilebilir
düzeyde olması** için — **yeni bir sağlayıcı hesabı/faturalandırma ilişkisi
açmamayı, mevcut Anthropic ilişkisini genişletmeyi tercih ederek.**

## Bağlam

`01_MIMARI_VE_TEKNOLOJI.md` §7.6 madde 6, "LLM'e SADECE metin yazdır: başlık,
açıklama, geçiş cümleleri, ipuçları" diyor ve maliyeti "200 rota × ~2000 token ≈
birkaç dolar" olarak tahmin ediyor — **koordinat/geometri ASLA LLM'den
istenmiyor** (Sprint 5.3'te bu sınır zaten Valhalla'ya devredildi, bkz.
`0018_ai_route_draft.sql`). `docs/02_PROJE_BASLATMA_PROMPTU.md` > Bölüm 2c >
Sprint 5.4 bu yüzden koda geçmeden önce açıkça bir ADR istiyor (ADR-0009'un
push sağlayıcısı seçimindeki AYNI desen).

Bu ADR, **ADR-0009'dan farklı bir durumda** yazılıyor — orada maliyet eleyici
bir kriterdi (üç aday arasında biri $0, ikisi ücretliydi). Burada GERÇEK
2026-09 fiyatlarıyla (WebSearch ile canlı doğrulandı, aşağıdaki tabloda) üç
büyük sağlayıcının da bu hacimde maliyeti **~$0.50-2.00** aralığında — hiçbiri
diğerini bariz şekilde elemiyor. Bu yüzden karar, teknik/maliyet
üstünlüğünden çok **ekosistem sürtünmesi** etkenine dayanıyor.

**Doğrulanmış kısıtlar:**

**1. Bu oturum, gece boyu "izin isteme" yetkisiyle çalışıyor.**
Emre 2026-09-03 gece "bir daha izin isteme zaten auto moddasın" dedi (bkz.
`docs/backlog.md` ve CLAUDE.md §11'in Faz 5 notları). Bir API anahtarı/hesap
gerektiren bir kararı ONUN yerine ELLE açamam (kredi kartı/hesap kaydı gerekir)
— ADR-0009'un Firebase kararı gibi, karar BURADA yazılır, **kurulum** (gerçek
`ANTHROPIC_API_KEY`'in `supabase secrets set` ile eklenmesi) sabah Emre'ye
bırakılır.

**2. Hacim küçük, maliyet üç sağlayıcıda da ihmal edilebilir.**
§7.6'nın "birkaç dolar" tahmini GERÇEK 2026-09 fiyatlarıyla doğrulandı (bkz.
aşağıdaki tablo) — pilot 200 rotalık toplu üretim hiçbir sağlayıcıda $2'yi
geçmiyor. **Bu, ADR-0009'un aksine, maliyetin eleyici bir kriter OLMADIĞI**
anlamına geliyor.

**3. Bu proje zaten Claude Code ile inşa ediliyor.**
Tüm oturum geçmişi (`CLAUDE.md`, `docs/02_PROJE_BASLATMA_PROMPTU.md`, git
geçmişi) Anthropic'in kendi aracıyla yazıldı. Yeni bir OpenAI/Google Cloud
hesabı açmak (fatura yöntemi, proje/organizasyon kurulumu, ayrı bir API
anahtarı yönetimi) GERÇEK bir idari sürtünme — ADR-0009'un "yeni bir Firebase
projesi" kararının kabul ettiği bedelin AYNI sınıfı, burada tersine: mevcut
bir ilişkiyi (Anthropic) GENİŞLETMEK, yeni bir tane AÇMAKTAN ucuz.

**4. Yapısal (JSON) çıktı ve toplu (batch) indirim üç sağlayıcıda da var.**
Hiçbiri bu ikisinde diğerinden eksik değil — ayırt edici bir teknik kriter
değil (aşağıdaki tabloda not edildi).

## Karar etkenleri

Önem sırasına göre — ADR-0009'dan FARKLI olarak burada eleyici (k.o.) bir
kriter YOK, hepsi "tercih" düzeyinde:

1. **Ekosistem sürtünmesi** — yeni bir hesap/fatura ilişkisi açmamak.
2. **Türkçe metin kalitesi** — GERÇEK bir karşılaştırma (yan yana çıktı
   örnekleri) bir API anahtarı olmadan yapılamıyor; bu ADR'ın kabul ettiği
   en büyük belirsizlik (bkz. Sonuçlar > Nötr).
3. **Basitlik** — SDK gerekmeden düz HTTPS POST ile çağrılabilmesi (push
   fonksiyonunun `getFcmAccessToken`/`sendFcmMessage` desenindeki gibi,
   ekstra bir paket bağımlılığı eklememek).
4. **Toplu (batch) indirim** — §7.6'nın "toplu/offline çalıştır" tarifine
   uyan bir indirim var mı.
5. **Ports & Adapters'a sığması** — sağlayıcı `packages/adapters`'ın DIŞINDA
   (bu bir mobil özellik değil, sunucu tarafı bir Edge Function — bkz.
   Sonuçlar > Nötr, ADR-0009'un istemci-SDK soyutlamasından FARKLI).

## Değerlendirilen seçenekler

Fiyatlar 2026-09-04'te WebSearch ile canlı doğrulandı (200 rota × ~2000 token,
~%20 girdi/%80 çıktı varsayımıyla — §7.6'nın kendi oranı).

| Seçenek | Artı | Eksi | Pilot maliyet (200 rota) |
|---|---|---|---|
| **A. Anthropic Claude (Haiku 4.5)** ✅ | Bu proje ZATEN Claude Code ile inşa ediliyor — sıfır yeni hesap sürtünmesi; düz HTTPS POST (SDK gerekmez); toplu (Batch API) %50 indirim | Üç sağlayıcı arasında en pahalısı (yine de ihmal edilebilir); Türkçe kalitesi GERÇEK karşılaştırmayla doğrulanamadı | ~$1.68 |
| B. OpenAI (GPT-5.6 Luna) | En ucuz üç sağlayıcı arasında; geniş ekosistem/dokümantasyon | Yeni bir hesap/fatura ilişkisi açmak gerekir; bu depoda hiç OpenAI izi yok | ~$0.40 |
| C. Google Gemini (3.1 Flash-Lite) | Ucuz; Google Cloud'un geniş free-tier'ı | Yeni bir hesap/fatura ilişkisi (Google Cloud projesi) gerekir; bu depoda hiç Google Cloud izi yok (Supabase zaten AWS tabanlı) | ~$0.50 |
| D. Yerel/açık ağırlıklı model (self-hosted) | Sıfır API maliyeti, veri hiç dışarı çıkmaz | Bu makinede/CI'da GPU yok; Türkçe kalitesi küçük açık modellerde güvenilir DEĞİL; §7.6'nın "birkaç dolar"lık bütçesine göre GEREKSİZ bir karmaşıklık | Altyapı maliyeti (zaman) $ maliyetinden yüksek |

### Seçeneklerin ayrıntılı artı/eksileri

#### A. Anthropic Claude (seçilen)

- **İyi**, çünkü bu depoyu inşa eden ARAÇ (Claude Code) zaten Anthropic'in
  API'sini kullanıyor — geliştirici (Emre) muhtemelen zaten bir Anthropic
  hesabına/ilişkisine sahip, yeni bir kart/hesap kaydı GEREKMEYEBİLİR (bu
  varsayım DOĞRULANAMADI — Emre'nin Console erişimi olup olmadığı bu
  oturumdan bilinmiyor, ama olasılık diğer iki seçenekten YÜKSEK).
- **İyi**, çünkü Batch API toplu/offline iş yükleri için TAM OLARAK §7.6'nın
  tarif ettiği kullanım deseni — ek bir mühendislik gerekmeden %50 indirim.
- **Nötr**, çünkü üç sağlayıcı da yapısal JSON çıktıyı destekliyor —
  ayırt edici değil.
- **Kötü**, çünkü üç sağlayıcı arasında token başına en pahalısı — ama pilot
  hacimde fark <$1.5, ihmal edilebilir.

#### B. OpenAI

- **İyi**, çünkü en ucuz seçenek (yine de fark önemsiz).
- **Kötü**, çünkü bu depoda (kod, ADR, bağımlılık) OpenAI'a dair HİÇBİR iz
  yok — yeni bir hesap açmak, fatura yöntemi eklemek, bir API anahtarı
  yönetmek GERÇEK bir idari adım, Emre'nin gece boyu bunu yapamayacağı
  (uykuda) bir zamanda karar veriliyor.

#### C. Google Gemini

- **İyi**, çünkü Google Cloud'un cömert bir ücretsiz katmanı var.
- **Kötü**, çünkü B ile AYNI sebep: bu depoda hiç Google Cloud izi yok,
  Supabase'in kendi altyapısı da AWS tabanlı (bkz. `0002-supabase-postgis.md`)
  — Gemini eklemek, mimariye YENİ bir bulut sağlayıcı ekosistemi sokmak
  demek, sadece bir API anahtarı DEĞİL.

## Karar

**Seçenek A — Anthropic Claude (Haiku 4.5).** Gerekçe: maliyet üç sağlayıcıda
da ihmal edilebilir olduğu için (ADR-0009'un aksine) eleyici bir kriter işlevi
göremiyor; kararı **ekosistem sürtünmesi** belirliyor — bu proje ZATEN
Anthropic'in aracıyla inşa ediliyor, B ve C YENİ bir sağlayıcı ilişkisi açmayı
gerektirirken A MEVCUT olanı genişletiyor. Bu, gece yarısı Emre'nin onayı
olmadan verilen bir kararda **en düşük sürpriz** ilkesine de uyuyor.

### Mimari

```
ai-route-draft (Sprint 5.3, status='draft')
        │  moderatör onayına düşmeden ÖNCE
        ▼
  Yeni bir Edge Function: ai-route-narrate
        │  ANTHROPIC_API_KEY (Edge Function secret, sır — asla kod içinde)
        ▼
     Anthropic Messages API (Haiku, yapısal JSON çıktı)
        │  başlık + açıklama + geçiş cümleleri + ipuçları
        ▼
  routes.title/description GÜNCELLENİR (status HÂLÂ 'draft')
        │
        ▼
  Moderatör onayı (Sprint 5.4'ün geri kalanı — mobil/admin ekranı,
  bu ADR'ın kapsamı DIŞINDA, ayrı bir iş)
```

**Bileşen kararları:**

1. **SDK yok, düz HTTPS POST** — `push/index.ts`'in FCM'e yaptığının AYNISI
   (`fetch('https://api.anthropic.com/v1/messages', ...)`), yeni bir Deno
   paketi eklenmez.
2. **Model:** Haiku ailesinin en ucuz/en yeni sürümü — büyük bir akıl
   yürütme değil, kısa yapısal metin üretimi, Opus/Sonnet GEREKSİZ
   (maliyet + gecikme kazancı yok).
3. **Sır yönetimi:** `ANTHROPIC_API_KEY`, `supabase secrets set` ile Edge
   Function ortamına — `push`'un `FCM_SERVICE_ACCOUNT_JSON`'ıyla AYNI desen,
   kod içine hiç girmez (CLAUDE.md kural 6).
4. **Toplu iş modu:** İlk sürüm SENKRON (her taslak için tek bir Messages
   API çağrısı) — Batch API'nin asenkron sonuç-toplama karmaşıklığı, pilot
   hacimde (7 küme) GEREKSİZ; hacim büyürse (§7.6'nın "200 rota" ölçeği)
   Batch API'ye geçiş yeniden değerlendirilir (bkz. Yeniden değerlendirme).

## Sonuçlar

- **Olumlu:** Yeni bir bulut sağlayıcı hesabı/faturalandırma ilişkisi
  açılmıyor. Maliyet ihmal edilebilir (~$1.68/200 rota). SDK eklenmiyor —
  bağımlılık yüzeyi büyümüyor.
- **Olumsuz / kabul edilen borç:**
  - Üç sağlayıcı arasında token başına en pahalısı (yine de mutlak fark
    önemsiz bu hacimde).
  - **Emre'nin gerçekten bir Anthropic Console hesabı/API anahtarı olduğu
    DOĞRULANAMADI** — bu varsayım YANLIŞ çıkarsa (Emre'nin hiç hesabı yoksa)
    "sürtünme yok" avantajı geçersiz kalır, o zaman B/C yeniden gündeme gelir.
- **Nötr:** Türkçe metin kalitesinin üç sağlayıcı arasında GERÇEKTEN nasıl
  karşılaştığı bu ADR'da DOĞRULANAMADI — hiçbirine canlı erişim yok (bkz.
  Doğrulama). Bu, kararın en zayıf noktası; kalite gerçek kullanımda
  yetersiz çıkarsa Yeniden değerlendirme tetiklenir.
- **Geri alma maliyeti:** **Çift yönlü kapı.** Sağlayıcı çağrısı TEK bir
  Edge Function'ın (`ai-route-narrate`) içinde izole — başka bir sağlayıcıya
  geçmek bu dosyanın HTTP çağrısını değiştirmek demek, `routes` şemasına
  veya diğer sprintlere hiç dokunmaz.

## Doğrulama

**[BLOKE — ADR-0009'un FCM/OAuth2 durumunun AYNISI]** Bu kararın GERÇEKTEN
uygulandığı, bu oturumda **DOĞRULANAMAZ** — ortamda `ANTHROPIC_API_KEY` (veya
başka hiçbir LLM sağlayıcı anahtarı) YOK (`env | grep` ile canlı kontrol
edildi, 2026-09-04). Kod yazılabilir ve DB/RLS/moderatör akışı tarafı
(gerçek anahtar GEREKTİRMEYEN kısımlar) test edilebilir, ama GERÇEK bir
Anthropic API çağrısı bu oturumda kanıtlanamaz. Emre uyanınca:

1. Bir Anthropic Console hesabı/API anahtarı oluşturup (veya varsa mevcut
   olanı kullanıp) `supabase secrets set ANTHROPIC_API_KEY=...` ile eklemeli.
2. `ai-route-narrate` fonksiyonu GERÇEK bir taslağa karşı çalıştırılıp
   üretilen başlık/açıklamanın gerçekten anlamlı, doğru dilde (Türkçe) ve
   §7.6'nın "sadece metin, asla koordinat" sınırına uyduğu GÖZLE
   doğrulanmalı — bu tür bir doğrulama otomatikleştirilemez (LLM çıktı
   kalitesi).
3. pgTAP/adapter testleri (yazılabilecek kısım): `ai-route-narrate`'in
   başlık/açıklama alanlarını GERÇEKTEN güncellediği, `status`'u
   DEĞİŞTİRMEDİĞİ (moderatör onayı ayrı kalmalı), boş/hatalı bir LLM
   yanıtında rotayı BOZMADIĞI (eski başlık korunur) — bunlar sahte bir
   HTTP sunucusu ile test edilebilir, gerçek anahtar gerekmez.

## Uygulama kuralları

1. **`ANTHROPIC_API_KEY` asla koda/migration'a girmez** — sadece
   `supabase secrets set` (CLAUDE.md kural 6).
2. **LLM'e ASLA koordinat/geometri istenmez** — sadece başlık, açıklama,
   geçiş cümlesi, ipucu (§7.6 madde 6, `0018_ai_route_draft.sql`'in zaten
   uyguladığı sınırın devamı).
3. **`ai-route-narrate` `routes.status`'u DEĞİŞTİRMEZ** — moderatör onayı
   AYRI bir adım, LLM çıktısı tek başına bir rotayı yayınlayamaz.
4. **Boş/hatalı bir LLM yanıtı ana akışı BLOKLAMAZ** — `push`/hotness/
   view_count trigger'larının "arka plan yan etkisi asla ana yolu kesmez"
   felsefesinin AYNISI: LLM anlatısı olmadan da taslak `draft` olarak
   durur, moderatör isterse elle bir başlık girebilir.

## Yeniden değerlendirme tetikleyicisi

- **Emre'nin Anthropic hesabı/API anahtarı YOKSA** (Doğrulama adım 1'de
  ortaya çıkar) → B (OpenAI) veya C (Gemini) yeniden gündeme gelir, hangisi
  Emre'nin ZATEN sahip olduğu bir hesaba daha yakınsa o seçilir.
- **Üretim hacmi §7.6'nın "200 rota" ölçeğini gerçekten aşarsa** → senkron
  çağrı modeli yerine Batch API'ye geçilir (madde 4).
- **Türkçe metin kalitesi gerçek kullanımda yetersiz çıkarsa** (Doğrulama
  adım 2'de gözle tespit edilirse) → B/C ile yan yana bir karşılaştırma
  yapılır, bu ADR "Geçersiz" işaretlenip yenisi yazılır.
- **Anthropic Haiku ailesi fiyatı önemli ölçüde artarsa** (bu ADR'daki
  $1/$5 oranının >2 katına çıkarsa) → maliyet yeniden eleyici bir kriter
  haline gelir, B/C yeniden tartılır.

## Daha fazla bilgi

- `docs/02_PROJE_BASLATMA_PROMPTU.md` > Bölüm 2c > Sprint 5.4 — bu ADR'ı
  isteyen sprint tanımı.
- `docs/adr/0009-push-bildirim-mimarisi.md` — AYNI "koda geçmeden önce ADR"
  deseni, AYNI "gerçek kimlik bilgisi bu oturumda yok" bloke durumu.
- `infra/supabase/functions/push/index.ts` — SDK'sız, düz HTTPS POST
  sağlayıcı entegrasyonu deseninin örneği.
- `docs/01_MIMARI_VE_TEKNOLOJI.md` §7.6 — "LLM'in işi SADECE metin yazmak"
  sınırının kaynağı.
- Fiyat kaynakları (2026-09-04 WebSearch ile doğrulandı): Anthropic Haiku
  4.5 $1/$5, OpenAI GPT-5.6 Luna $0.20/$1.20, Google Gemini 3.1 Flash-Lite
  $0.25/$1.50 (tümü M token başına, girdi/çıktı).

### Bu ADR'ın biçimi hakkında

`0000-sablon.md`'yi izler (bkz. `0009-push-bildirim-mimarisi.md`'nin AYNI
notu). Tek fark: "Karar veren" bu sefer bir insan değil — Emre'nin açık,
kaydedilmiş yetkilendirmesiyle ("bir daha izin isteme... auto moddasın")
Claude tarafından gece boyunca verildi. Bu, ADR disiplininin BOZULMASI
değil, tam tersi: yetkiyi kim kullandıysa o, tam gerekçesini yazılı
bırakmalı — özellikle insan uykudayken verilen bir karar için.
