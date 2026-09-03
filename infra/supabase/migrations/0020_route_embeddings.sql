-- Faz 5, Sprint 5.5 — İçerik bazlı öneri (§7.6 madde "İçerik bazlı: rota
-- açıklamalarını pgvector ile embed et. ~50 satır kod"). Bkz.
-- docs/adr/0011-icerik-onerisi-embedding-secimi.md,
-- infra/supabase/functions/route-embed/index.ts.
--
-- `vector` extension ZATEN kurulu (0001_extensions.sql) — yeni bir
-- extension GEREKMEDİ, sadece bir sütun + bir benzerlik sorgusu.
--
-- Boyut 1024 — Voyage AI'nin `voyage-3.5-lite` modelinin çıktı boyutu
-- (ADR-0011). Sağlayıcı değişirse bu sütun DROP edilip yeniden
-- oluşturulmalı (embedding'ler karşılaştırılamaz — farklı modellerin
-- vektör uzayları birbirine denk DEĞİL), bkz. ADR-0011 > Geri alma maliyeti.
alter table routes add column embedding vector(1024);

-- Yaklaşık en-yakın-komşu araması için IVFFlat indeksi. `lists=100`
-- (pgvector'ün kendi belgelenmiş "satır sayısının karekökü" kuralı —
-- ~10k rota beklenen ölçekte (Faz 5 pilot + ötesi) makul bir başlangıç,
-- ölçek büyürse yeniden ayarlanmalı). Sadece embedding'i OLAN satırlar
-- indekslenir (partial index) — henüz embed edilmemiş taslaklar/kullanıcı
-- rotaları indeks şişirmesin.
create index routes_embedding_idx on routes
  using ivfflat (embedding vector_cosine_ops)
  with (lists = 100)
  where embedding is not null;

-- "Benzer rotalar" — SADECE yayınlanmış VE embed edilmiş rotalar arasından,
-- kendisi HARİÇ, kosinüs mesafesine göre en yakın `p_limit` tanesi.
create or replace function similar_routes(p_route_id uuid, p_limit integer default 5)
returns table (route_id uuid, title text, distance double precision)
language sql
stable
as $$
  select r2.id, r2.title, r2.embedding <=> r1.embedding
  from routes r1
  join routes r2 on r2.id <> r1.id
  where r1.id = p_route_id
    and r1.embedding is not null
    and r2.embedding is not null
    and r2.status = 'published'
  order by r2.embedding <=> r1.embedding
  limit p_limit;
$$;

-- `routes` zaten public select edilebilen bir tablo (yayınlanmış olanlar
-- için) — bu fonksiyon o görünürlüğün DIŞINA çıkmıyor (r2.status='published'
-- şartı zaten RLS'in izin verdiğinin bir alt kümesi), SECURITY DEFINER
-- gerekmiyor, invoker'ın kendi grant'ları yeterli.
grant execute on function similar_routes(uuid, integer) to authenticated, anon;

-- `route-embed` Edge Function'ının embedding YAZMASI için — 0018/0019'un
-- AYNI dersi, baştan ekleniyor bu sefer (service_role'ün routes'ta select/
-- insert/update'i zaten var, embedding sütunu için EK bir grant gerekmiyor
-- çünkü sütun bazlı değil tablo bazlı GRANT UPDATE zaten kapsıyor —
-- 0019_route_ai_pois.sql'in `grant update on routes to service_role`'ü).
