---
status: "Kabul edildi"
date: 2026-09-05
decision-makers: Claude (Emre'nin canlı onayıyla)
consulted: —
informed: —
---

# ADR-0012: AI rota anlatısı için LLM sağlayıcısı revizyonu — Google Gemini (ADR-0010'u değiştirir)

- **Durum:** Kabul edildi (2026-09-05) — ADR-0010'u geçersiz kılar
- **Tarih:** 2026-09-05
- **Kapı tipi:** Çift yönlü (tek bir Edge Function'ın arkasında izole, ADR-0010'un öngördüğü AYNI kapı)
- **Karar veren:** Claude (Emre'nin canlı onayıyla)

## Özet (Y-Statement)

**Faz 5 Sprint 5.4'ün** (AI taslak rotalara başlık/açıklama yazdırma)
bağlamında, **Emre'nin ELİNDE ZATEN bir Google AI (Gemini) API anahtarı
olması, ama Anthropic Console erişimi/anahtarı OLMAMASI** ile karşı karşıya
kalınca, **Google Gemini API'sine** geçtik; **ADR-0010'un seçtiği
Anthropic Claude'u** bıraktık — **ADR-0010'un kendi "Yeniden değerlendirme
tetikleyicisi" madde 1'inde ("Emre'nin Anthropic hesabı/API anahtarı
YOKSA → B/C yeniden gündeme gelir") ÖNGÖRÜLEN durumun BİREBİR gerçekleşmesi**
için — **var olan, doğrulanmış bir anahtarı kullanmayı, doğrulanamamış bir
varsayıma (Emre'nin Anthropic hesabı olduğu) dayanmaya tercih ederek.**

## Bağlam

ADR-0010, "Emre muhtemelen zaten bir Anthropic hesabına sahip" varsayımını
**DOĞRULANAMADI** olarak işaretlemiş ve bunu açık bir yeniden değerlendirme
tetikleyicisi yapmıştı (bkz. ADR-0010 > Yeniden değerlendirme tetikleyicisi
madde 1). 2026-09-05'te Emre iki Google AI (Gemini) API anahtarı paylaştı,
Anthropic/Voyage anahtarı paylaşmadı — varsayım **YANLIŞ** çıktı, tetikleyici
tam da öngörüldüğü gibi ateşlendi.

Bu, ADR-0010'un kendi mantığının (ekosistem sürtünmesi > teknik üstünlük)
DEĞİŞMESİ değil, aynı mantığın **farklı bir girdiyle** yeniden çalıştırılması:
"mevcut, sürtünmesiz bir ilişkiyi genişlet" ilkesi şimdi Anthropic yerine
Google'ı işaret ediyor, çünkü sürtünmesiz olan (zaten var olan hesap) artık
Google.

## Karar etkenleri

ADR-0010'daki AYNI sıralama, güncellenmiş girdiyle:

1. **Ekosistem sürtünmesi** — artık Google, çünkü doğrulanmış anahtar orada.
2. **ADR-0011 (embedding) ile tutarlılık** — Voyage AI de aynı sebeple
   (Anthropic'in "kendi tavsiyesi" mantığı) gündemden düşüyor; embedding
   tarafı da AYNI oturumda ADR-0013 ile Gemini'ye taşınıyor — tek bir
   sağlayıcı ilişkisi (Google), iki ayrı hesap yerine.
3. **Basitlik** — Gemini'nin `generateContent` REST uç noktası da SDK
   gerektirmeden düz HTTPS POST ile çağrılabiliyor, ADR-0010'un 2.
   uygulama kuralı (SDK yok) korunuyor.
4. **Yapısal (JSON) çıktı** — Gemini `responseMimeType: "application/json"`
   ile yapısal çıktıyı destekliyor, ADR-0010'un aradığı özellik hâlâ var.

## Karar

**Google Gemini — `gemini-flash-lite-latest` modeli.** Anthropic Haiku'nun
"en ucuz/en yeni, kısa yapısal metin üretimi için akıl yürütme gereksiz"
gerekçesinin Gemini ailesindeki karşılığı Flash-Lite tier'ı — Pro/Flash
(muhakeme ağırlıklı, daha pahalı modeller) bu iş için GEREKSİZ, ADR-0010'un
4. karar etkeninin (basitlik) aynısı.

### Mimari (ADR-0010'dakiyle AYNI, sadece sağlayıcı değişti)

```
ai-route-draft (Sprint 5.3, status='draft')
        │
        ▼
  ai-route-narrate (DEĞİŞMEDİ — sadece içindeki HTTP çağrısı değişti)
        │  GEMINI_API_KEY (Edge Function secret)
        ▼
  Gemini generateContent API (flash-lite, responseMimeType=application/json)
        │  başlık + açıklama
        ▼
  routes.title/description GÜNCELLENİR (status HÂLÂ 'draft')
```

**Değişen uygulama kuralları:**

1. Ortam değişkeni `ANTHROPIC_API_KEY` → `GEMINI_API_KEY`,
   `ANTHROPIC_MODEL` → `GEMINI_MODEL` (varsayılan
   `gemini-flash-lite-latest`).
2. Uç nokta: `https://generativelanguage.googleapis.com/v1beta/models/
   {model}:generateContent?key={GEMINI_API_KEY}` — anahtar header yerine
   query string'de (Gemini REST API'nin kendi kimlik doğrulama şekli,
   Anthropic'in `x-api-key` header'ından FARKLI).
3. **ADR-0010'un DEĞİŞMEYEN kuralları** (bu ADR'ın kapsamı DIŞINDA):
   LLM'e asla koordinat istenmez, `routes.status` değiştirilmez, boş/hatalı
   yanıt ana akışı bloklamaz.

## Sonuçlar

- **Olumlu:** Emre'nin ZATEN sahip olduğu, doğrulanmış bir anahtarla kabul
  kriterleri GERÇEKTEN doğrulanabilir hale geldi (ADR-0010'un "Doğrulama"
  bloğu artık BLOKE değil).
- **Olumsuz / kabul edilen borç:** Anthropic Haiku ile Gemini Flash-Lite
  arasında Türkçe metin kalitesi karşılaştırması yine yapılmadı (tek
  sağlayıcı denendi) — ADR-0010'un aynı zayıf noktası burada da geçerli,
  gerçek kullanımda kalite yetersiz çıkarsa yeniden değerlendirilir.
- **Geri alma maliyeti:** ADR-0010 ile AYNI — çift yönlü, tek dosya.

## Doğrulama

**TAMAMLANDI (2026-09-05).** `GEMINI_API_KEY` Emre tarafından sağlandı,
`supabase secrets set` ile eklendi, `ai-route-narrate` remote'a deploy
edildi. Gerçek bir Gemini `generateContent` çağrısı geçici bir prob
fonksiyonuyla (sentetik 2 POI'li bir taslak, sonra kendi verisini SİLDİ —
kalıcı test verisi bırakmadı) canlı doğrulandı: `status: 200`, üretilen
başlık ("Ankara'nın Kalbinde Tarih ve Kahve Yolculuğu") ve açıklama
GERÇEKTEN Türkçe, anlamlı, SADECE duraklar hakkında (koordinat/mesafe
tahmin etmiyor) — §7.6'nın sınırına uyuyor. ADR-0010'un "Türkçe kalitesi
DOĞRULANAMADI" notu artık geçersiz.

**Gerçek pilot veriyle de AYRICA doğrulandı (2026-09-05, yerel ortamda):**
Ankara/Çankaya bbox'ından `poi-ingest` (349 gerçek POI) → `ai-route-draft`
(7 gerçek taslak) → `ai-route-narrate` zinciri uçtan uca çalıştırıldı,
7 rotanın TAMAMI `status: 'narrated'` döndü. Üretilen başlıklar/açıklamalar
GÖZLE incelendi — hepsi anlamlı, doğru Türkçe, gerçek POI isimlerini
(Anıtkabir, Coffee Project, Mustafa Ayaz Müzesi, vb.) doğal bir anlatıya
örüyor, koordinat/mesafe HİÇ tahmin etmiyor.

## Daha fazla bilgi

- `docs/adr/0010-ai-rota-anlatisi-llm-secimi.md` — bu ADR'ın değiştirdiği,
  orijinal karar ve tam karar etkenleri tablosu (B/C seçeneklerinin
  değerlendirmesi burada TEKRARLANMADI, hâlâ geçerli).
- `docs/adr/0013-icerik-onerisi-gemini-embedding-revizyon.md` — AYNI
  oturumda, AYNI sebeple embedding tarafının Voyage'dan Gemini'ye taşınması.
