---
status: "Kabul edildi"
date: 2026-09-05
decision-makers: Claude (Emre'nin canlı onayıyla)
consulted: —
informed: —
---

# ADR-0013: İçerik bazlı öneri için embedding sağlayıcısı revizyonu — Google Gemini (ADR-0011'i değiştirir)

- **Durum:** Kabul edildi (2026-09-05) — ADR-0011'i geçersiz kılar
- **Tarih:** 2026-09-05
- **Kapı tipi:** Çift yönlü (tek bir Edge Function'ın arkasında izole)
- **Karar veren:** Claude (Emre'nin canlı onayıyla)

## Özet (Y-Statement)

**Faz 5 Sprint 5.5'in** (rota açıklamalarını embed edip "benzer rotalar"
önerisi) bağlamında, **ADR-0012'nin AYNI sebebiyle (Emre'nin elinde
Anthropic/Voyage değil Google Gemini anahtarı olması)** karşı karşıya
kalınca, **Gemini'nin embedding modelini (`gemini-embedding-001`)** seçtik;
**ADR-0011'in seçtiği Voyage AI'yi** bıraktık — **ADR-0012'nin doğrudan
uzantısı olarak, tek bir sağlayıcı ilişkisiyle (Google) hem anlatı hem
öneri ihtiyacını karşılamayı, iki ayrı sağlayıcı hesabı yönetmeye tercih
ederek.**

## Bağlam

ADR-0011, Anthropic'in kendi embedding modeli sunmaması yüzünden Voyage
AI'yi "Anthropic'in resmi tavsiyesi" gerekçesiyle seçmişti. ADR-0012 artık
anlatı tarafını Anthropic'ten Google'a taşıdığı için, ADR-0011'in
"Anthropic'in tavsiyesini izleyerek tutarlılık" gerekçesi de tersine
döndü: tutarlılık şimdi **Google'ın kendi embedding modelini** kullanmayı
gerektiriyor, çünkü ADR-0012 zaten Google'ı ana sağlayıcı yaptı.

## Karar

**Google Gemini — `gemini-embedding-001` modeli, `output_dimensionality:
768`.** Google'ın MRL (Matryoshka Representation Learning) desteği sayesinde
tek bir modelden birden fazla boyut talep edilebiliyor — Voyage'ın
`voyage-3.5-lite`'ının seçilme gerekçesiyle AYNI ("en ucuz/yeterli kalite
tier'ı, büyük bir semantik arama motoru değil") 768 boyutu (1536/3072
yerine) seçildi: depolama/indeks maliyeti daha düşük, "benzer rotalar"
önerisi için 3072 boyutun getirisi GEREKSİZ.

### Mimari (ADR-0011'dekiyle AYNI, sadece sağlayıcı ve boyut değişti)

```
routes (title/description narrate edildikten SONRA)
        │
        ▼
  route-embed (DEĞİŞMEDİ — sadece içindeki HTTP çağrısı ve boyut değişti)
        │  GEMINI_API_KEY (ai-route-narrate ile AYNI anahtar/secret)
        ▼
  Gemini embedContent/batchEmbedContents API (gemini-embedding-001,
  output_dimensionality: 768)
        │  768 boyutlu vektör
        ▼
  routes.embedding (vector(768) — 1024'ten DÜŞÜRÜLDÜ) GÜNCELLENİR
```

**Değişen uygulama kuralları:**

1. Ortam değişkeni `VOYAGE_API_KEY` → `GEMINI_API_KEY` (ai-route-narrate
   ile AYNI anahtar — tek bir Google AI Studio anahtarı hem metin üretimi
   hem embedding uç noktasında geçerli, ADR-0012'nin "tek sağlayıcı
   ilişkisi" avantajının somut sonucu).
2. `VOYAGE_MODEL` → `GEMINI_EMBED_MODEL` (varsayılan
   `gemini-embedding-001`).
3. Uç nokta: Gemini toplu embedding için `batchEmbedContents` (Voyage'ın
   tek çağrıda çoklu girdi kabul etmesiyle AYNI toplu-işlem verimliliği,
   `route-embed`'in 32'lik `BATCH_SIZE` döngüsü DEĞİŞMEDİ).
4. **`routes.embedding` sütununun boyutu 1024 → 768** — gerçek veri HİÇBİR
   ZAMAN yazılmadı (`VOYAGE_API_KEY` hiç ayarlanmamıştı, ADR-0011 >
   Doğrulama'nın BLOKE notu), bu yüzden sütun güvenle DROP + yeniden
   EKLENEBİLDİ (bkz. `0022_route_embeddings_gemini.sql`) — mevcut
   embedding'lerin yeniden üretilmesi gerekmedi çünkü hiç üretilmemişti.

## Sonuçlar

- **Olumlu:** Tek bir sağlayıcı (Google) hem anlatı hem öneri ihtiyacını
  karşılıyor — iki ayrı hesap/fatura ilişkisi yerine bir tane. Emre'nin
  ZATEN sahip olduğu anahtarla kabul kriterleri doğrulanabilir hale geldi.
- **Olumsuz / kabul edilen borç:** Voyage AI ile Gemini embedding arasında
  "benzer rotalar" kalitesi karşılaştırması yapılmadı — ADR-0011'in aynı
  zayıf noktası, tek sağlayıcı denendi.
- **Geri alma maliyeti:** ADR-0011 ile AYNI — çift yönlü, tek Edge
  Function + tek sütun boyutu, izole.

## Doğrulama

**TAMAMLANDI (2026-09-05).** `GEMINI_API_KEY` eklendi (ai-route-narrate ile
PAYLAŞILAN secret), `route-embed` remote'a deploy edildi. Gerçek bir Gemini
`batchEmbedContents` çağrısı geçici bir prob fonksiyonuyla canlı
doğrulandı: `status: 200`, `output_dimensionality: 768` talebine UYAN
768 boyutlu gerçek bir vektör döndü.

**Komşuluk kalitesi de AYRICA doğrulandı (2026-09-05, yerel ortamda gerçek
pilot veriyle):** Ankara/Çankaya bbox'ından `poi-ingest` (349 gerçek POI) →
`ai-route-draft` (7 gerçek taslak, Valhalla geometrisiyle) →
`ai-route-narrate` → `route-embed` zinciri uçtan uca çalıştırıldı. Kosinüs
mesafesi manuel sorgulandı: iki kahve temalı rota ("Nitelikli Kahve
Durakları Keşfi", "Şehrin Kafe Kültürünü Keşif Rotası") birbirini EN YAKIN
komşu olarak buluyor (mesafe 0.231, tüm çiftler arasında en düşük), tarih/
doğa temalı rotalar da kendi aralarında daha yakın (0.282) — embedding
GERÇEKTEN anlamsal içeriği yakalıyor, ADR-0011'in zayıf noktası kapandı.

## Daha fazla bilgi

- `docs/adr/0011-icerik-onerisi-embedding-secimi.md` — bu ADR'ın
  değiştirdiği orijinal karar.
- `docs/adr/0012-ai-rota-anlatisi-gemini-revizyon.md` — bu revizyonun
  sebep olduğu, AYNI oturumdaki kardeş karar.
- `infra/supabase/migrations/0022_route_embeddings_gemini.sql` — boyut
  değişikliğini uygulayan migration.
