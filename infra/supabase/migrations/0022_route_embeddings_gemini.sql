-- Faz 5, Sprint 5.5 revizyonu — ADR-0011 Voyage AI'dan ADR-0013 Gemini
-- embedding'e geçiş (ADR-0012'nin ADR-0010 için yaptığı AYNI revizyonun
-- embedding tarafı). Bkz. docs/adr/0013-icerik-onerisi-gemini-embedding-
-- revizyon.md.
--
-- `routes.embedding` hiçbir zaman GERÇEK veri içermedi — VOYAGE_API_KEY bu
-- depoda hiç ayarlanmamıştı (ADR-0011 > Doğrulama'nın BLOKE notu), bu
-- yüzden sütun güvenle DROP + yeniden EKLENEBİLİYOR. Mevcut embedding'lerin
-- yeniden üretilmesi GEREKMEZ çünkü hiç üretilmemişti.
drop index if exists routes_embedding_idx;
alter table routes drop column if exists embedding;

-- Boyut 768 — gemini-embedding-001'in MRL (Matryoshka) desteğiyle talep
-- edilen `output_dimensionality` (ADR-0013), Voyage'ın 1024'ünden DÜŞÜK.
alter table routes add column embedding vector(768);

create index routes_embedding_idx on routes
  using ivfflat (embedding vector_cosine_ops)
  with (lists = 100)
  where embedding is not null;
