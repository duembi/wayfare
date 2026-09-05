---
status: "Kabul edildi"
date: 2026-09-04
decision-makers: Claude (Emre'nin "auto mod" yetkisiyle, gece boyunca)
consulted: —
informed: Emre (sabah)
---

# ADR-0011: İçerik bazlı öneri için embedding sağlayıcısı — Voyage AI

- **Durum:** Geçersiz (ADR-0013 ile değiştirildi, 2026-09-05 — ADR-0012'nin
  aynı sebebiyle, Anthropic yerine Google Gemini'ye geçildi)
- **Tarih:** 2026-09-04
- **Kapı tipi:** Çift yönlü (tek bir Edge Function'ın arkasında izole)
- **Karar veren:** Claude (Emre'nin gece boyu "izin isteme" yetkisiyle)

## Özet (Y-Statement)

**Faz 5 Sprint 5.5'in** (rota açıklamalarını embed edip "benzer rotalar"
önerisi, §7.6 madde "içerik bazlı öneri") bağlamında, **Anthropic'in kendi
embedding modeli OLMAMASI** ile karşı karşıyayken, **Voyage AI'yi**
(`voyage-3.5-lite`) seçtik; **OpenAI/Google embedding API'lerini** eledik —
**Anthropic'in kendi RESMİ tavsiyesi olması ve maliyetin tüm sağlayıcılarda
ihmal edilebilir düzeyde olması** için — **ADR-0010'un "mevcut ilişkiyi
genişlet" mantığını (bu sefer dolaylı — Anthropic'in KENDİ tavsiye ettiği
ortak) devam ettirerek.**

## Bağlam

Anthropic **kendi embedding modelini sunmuyor** (WebSearch ile 2026-09-04'te
doğrulandı — "Claude embeddings" diye bir şey yok) ve **Voyage AI'yi resmi
olarak tavsiye ediyor** (Anthropic'in kendi dokümantasyonu, `docs.claude.com`).
Bu, ADR-0010'un "mevcut Anthropic ilişkisini genişlet" gerekçesini BİREBİR
uygulanamaz kılıyor (Anthropic'in kendisi bu işi yapmıyor) ama **dolaylı**
olarak geçerli kılıyor: Voyage, Anthropic'in KENDİ seçtiği ortak.

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Pilot maliyet (200 rota, ~100 token/açıklama) |
|---|---|---|---|
| **A. Voyage AI (`voyage-3.5-lite`)** ✅ | Anthropic'in RESMİ tavsiyesi; $0.02/M token (WebSearch ile 2026-09-04 doğrulandı) — pilot hacimde ~$0.0004, sıfıra yakın | Yeni bir hesap/API anahtarı (`VOYAGE_API_KEY`) — ama ADR-0010 zaten bu sürtünmeyi kabul etti | ~$0.0004 |
| B. OpenAI (`text-embedding-3-small`) | Yaygın, ucuz | Bu depoda hiç OpenAI izi yok (ADR-0010'un B seçeneğini eleme gerekçesiyle AYNI) | ~$0.0004 (benzer ölçek) |
| C. Google (Gemini embedding) | Ücretsiz katman cömert | Bu depoda hiç Google Cloud izi yok (ADR-0010'un C seçeneğini eleme gerekçesiyle AYNI) | ~$0 (free tier) |

## Karar

**Seçenek A — Voyage AI.** ADR-0010'daki B/C'yi eleme gerekçeleri (yeni bir
bulut sağlayıcı ekosistemi açmamak) burada da geçerli — TEK fark, "mevcut
ilişkiyi genişletmek" hedefi burada Anthropic'in KENDİ tavsiyesini izlemek
biçiminde tezahür ediyor. Maliyet üçünde de sıfıra yakın, eleyici değil.

### Mimari

```
routes (source='ai', title/description narrate edildikten SONRA — Sprint 5.4)
        │
        ▼
  Yeni bir Edge Function: route-embed
        │  VOYAGE_API_KEY (Edge Function secret)
        ▼
     Voyage AI Embeddings API (voyage-3.5-lite)
        │  1024 boyutlu vektör
        ▼
  routes.embedding (yeni sütun, vector(1024)) GÜNCELLENİR
        │
        ▼
  RouteDetailScreen'de "benzer rotalar" — mevcut embedding'e `<->`
  mesafesiyle en yakın N rota (0001_extensions.sql'in ZATEN kurulu
  `vector` extension'ı, yeni bir extension GEREKMEZ)
```

## Sonuçlar

- **Olumlu:** Maliyet sıfıra yakın. `vector` extension zaten kurulu, yeni
  bir DB bağımlılığı yok. Anthropic'in kendi tavsiyesini izleyerek
  ADR-0010'un tutarlılığı korunuyor.
- **Olumsuz / kabul edilen borç:** Yeni bir `VOYAGE_API_KEY` gerekiyor —
  ADR-0010'un `ANTHROPIC_API_KEY`'iyle AYNI kategori bir kurulum adımı,
  Emre'ye ek bir görev daha (bkz. Doğrulama).
- **Geri alma maliyeti:** Çift yönlü — tek bir Edge Function'ın içinde
  izole, `routes.embedding` sütununun BOYUTU (1024) sağlayıcıya özgü,
  değişirse mevcut embedding'lerin YENİDEN üretilmesi gerekir (ucuz, ama
  sıfır değil).

## Doğrulama

**[BLOKE — ADR-0010'un AYNISI]** `VOYAGE_API_KEY` bu ortamda YOK — gerçek
embedding üretimi bu oturumda doğrulanamaz. Retrieval (benzerlik sorgusu)
tarafı SENTETİK vektörlerle pgTAP'ta test edilebilir ve edildi (bkz.
`infra/supabase/migrations/0020_route_embeddings.sql`,
`infra/supabase/tests/route_embeddings_test.sql`). Emre `VOYAGE_API_KEY`'i
ekledikten sonra `route-embed` fonksiyonu gerçek bir taslağa karşı
çalıştırılıp üretilen vektörün gerçekten anlamlı komşuluklar verdiği
(GÖZLE, iki benzer içerikli rotanın gerçekten birbirine yakın çıktığı)
doğrulanmalı.

## Daha fazla bilgi

- `docs/adr/0010-ai-rota-anlatisi-llm-secimi.md` — bu ADR'ın eleme
  mantığının doğrudan devamı.
- `docs/01_MIMARI_VE_TEKNOLOJI.md` §7.6 — "içerik bazlı, ~50 satır kod"
  önerisinin kaynağı.

### Bu ADR'ın biçimi hakkında

ADR-0010'un notunun AYNISI geçerli — orantılı olarak daha kısa tutuldu
(karar zaten ADR-0010'un mantığının doğrudan bir uzantısı, tekrar
gerekçelendirmeye gerek yok).
