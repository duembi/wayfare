-- Rota (route) tablosu — uygulamanın birinci sınıf veri tipi. Şema
-- docs/01_MIMARI_VE_TEKNOLOJI.md §2.1'den, iki değişiklikle:
--   1. travel_mode 'car'/'transit' İÇERMİYOR — CLAUDE.md §1 "navigasyon
--      uygulaması DEĞİLDİR" diyor, v1 sadece yürüyüş/bisiklet/scooter
--      (kural 1: faz dışı özellik yazma). Enum'a sonra değer eklemek ucuz,
--      şimdi eklemek kapsam dışı.
--   2. RLS bu dosyada eklendi (dokümanda yok) — CLAUDE.md kural 5.
create type travel_mode as enum ('walk', 'bike', 'scooter');
create type route_category as enum (
  'nature',
  'culture',
  'fashion',
  'art',
  'food',
  'history',
  'nightlife'
);

create table routes (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references profiles (id) on delete cascade,
  title text not null check (length(title) between 3 and 120),
  description text,
  categories route_category[] not null default '{}',
  mode travel_mode not null,

  -- GEOMETRİ: iki ayrı sütun. geom = tam çözünürlük + yükseklik (detay
  -- ekranı), geom_preview = ST_Simplify'lı (keşif listesi). Aynı 50 rotalık
  -- listede tam geometri 4MB/6sn'ye karşı basitleştirilmiş ~60KB olur.
  --
  -- geom_preview GENERATED DEĞİL (aşağıdaki trigger'da elle set edilir):
  -- 02_PROJE_BASLATMA_PROMPTU.md Sprint 1.3 "Kaydetmeden önce ST_Simplify —
  -- hem geom hem geom_preview üret" diyor — yani her kayıtta (sadece
  -- yayınlamada değil) üretilmeli. Ayrıca yayınlanan bir rotada geom_preview
  -- MUTLAKA gizlilik budamasından SONRAKİ geom'dan türemeli, yoksa preview
  -- budanmamış uç noktaları (ev adresi) sızdırır — GENERATED ALWAYS AS ile
  -- bunu garanti edemezdik çünkü budama da bir trigger'da oluyor ve
  -- generated column ifadeleri trigger'lardan ÖNCE, ham NEW.geom üzerinde
  -- değerlendirilir.
  geom geography(LineStringZ, 4326) not null,
  geom_preview geography(LineString, 4326) not null,

  -- TÜRETİLMİŞ SÜTUNLAR: uygulamada değil, DB'de hesaplanır.
  -- ST_StartPoint 3D (Z'li) geom'dan 3D nokta üretir ama start_point sütunu
  -- kasıtlı olarak 2D (yakınlık sorguları için yükseklik önemsiz) — canlı
  -- test ederken "Geometry has Z dimension but column does not" hatasıyla
  -- yakalandı, ST_Force2D ile düzeltildi. ST_Envelope zaten 2D üretiyor
  -- (ayrıca doğrulandı), bbox'ta buna gerek yok.
  start_point geography(Point, 4326) generated always as (
    ST_Force2D(ST_StartPoint(geom::geometry))::geography
  ) stored,
  bbox geometry(Polygon, 4326) generated always as (
    ST_Envelope(geom::geometry)
  ) stored,
  length_m double precision generated always as (ST_Length(geom)) stored,

  elevation_gain_m double precision,
  est_duration_s integer,

  -- DENORMALİZE SAYAÇLAR: bakımı trigger ile yapılır (Faz 2), COUNT(*) ASLA.
  star_count integer not null default 0,
  comment_count integer not null default 0,
  completion_count integer not null default 0,

  hotness double precision not null default 0,
  source text not null default 'user' check (source in ('user', 'ai', 'import')),
  status text not null default 'draft'
    check (status in ('draft', 'published', 'flagged', 'removed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- İNDEKSLER — bunlar olmadan 10k satırda bile sequential scan yenir.
create index routes_start_gix on routes using gist (start_point);
create index routes_bbox_gix on routes using gist (bbox);
create index routes_geom_gix on routes using gist (geom);
create index routes_hotness_idx on routes (hotness desc) where status = 'published';
create index routes_cat_gin on routes using gin (categories);
create index routes_creator_idx on routes (creator_id, created_at desc);

-- updated_at'i her UPDATE'te tazele.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger routes_set_updated_at
  before update on routes
  for each row execute function public.set_updated_at();

-- CLAUDE.md kural 8 (mutlak, istisnası yok): yayınlanan rota geometrisinin
-- ilk/son 150m'si budanır — ev adresi mahremiyeti. status 'published'e
-- geçtiği her an tetiklenir, hangi ekranın "yayınla" dediği önemli değil;
-- kural şemada, uygulama katmanında unutulabilecek bir yerde değil.
--
-- Kenar durumu: 150m + 150m'den kısa rotalarda (length_m <= 300) budama her
-- iki uçtan toplam uzunluğun %40'ını GEÇMEYECEK şekilde kelepçelenir — sıfır
-- uzunluklu/geçersiz bir geometri üretmek yerine orantılı biçimde budar.
-- Gerçek yürüyüş/bisiklet rotaları neredeyse hiçbir zaman bu kadar kısa
-- olmaz; bu sadece dejenere girdilere karşı bir güvenlik ağı.
--
-- geom_preview ÜRETİMİ BURAYA (aynı trigger'a) BİLEREK KONDU, ayrı bir
-- trigger'a değil: sıra kritik. Önce gizlilik budaması NEW.geom'u değiştirir,
-- SONRA geom_preview o budanmış geom'dan ST_Simplify ile üretilir. Ayrı
-- trigger'larda çalışma sırası garanti edilemezdi (aynı isim alfabetik sıraya
-- göre çalışır, kırılgan); tek fonksiyonda sıra kod okunarak garanti edilir.
-- Her INSERT/UPDATE'te (sadece yayınlamada değil) çalışır çünkü Sprint 1.3
-- spesifikasyonu "kaydetmeden önce hem geom hem geom_preview üret" diyor —
-- taslak kaydederken de editör önizlemesi güncel kalmalı.
--
-- [security-auditor bulgusu, KRİTİK, düzeltildi] Önceki koşul sadece
-- draft→published GEÇİŞİNDE budama uyguluyordu (old.status IS DISTINCT FROM
-- 'published'). Zaten yayınlanmış bir rotaya (old.status = new.status =
-- 'published') doğrudan PostgREST üzerinden yeni, budanmamış bir geom PATCH
-- edilirse bu koşul false oluyordu — budama ATLANIYOR, ama geom_preview
-- koşulsuz üretildiğinden budanmamış uç noktaları (ev adresi) sızdırıyordu.
-- RLS sadece creator_id kontrol ediyor, geom/status'e dokunmuyor — yani
-- kullanıcının KENDİ rotası üzerinde bu her zaman mümkündü. Düzeltme: geom
-- gerçekten DEĞİŞMİŞSE (old.geom IS DISTINCT FROM new.geom) da tetikle —
-- aynı geom'un tekrar gönderilmesi (idempotent resync) zaten-budanmış
-- değeri tekrar budamaz çünkü IS DISTINCT FROM bu durumda false döner.
create or replace function public.before_route_save()
returns trigger
language plpgsql
as $$
declare
  trim_m double precision;
  total_m double precision;
  start_fraction double precision;
  end_fraction double precision;
begin
  if new.status = 'published'
    and (
      tg_op = 'INSERT'
      or old.status is distinct from 'published'
      or old.geom is distinct from new.geom
    )
  then
    total_m := ST_Length(new.geom);
    trim_m := least(150, total_m * 0.4);
    start_fraction := trim_m / total_m;
    end_fraction := 1 - (trim_m / total_m);

    new.geom := ST_LineSubstring(
      new.geom::geometry, start_fraction, end_fraction
    )::geography;
  end if;

  -- geom_preview sütunu 2D (bkz. yukarıdaki sütun yorumu) ama ST_Simplify
  -- Z'li girdinin Z'sini korur — start_point'te yakalanan aynı hata burada da
  -- çıktı ("Geometry has Z dimension but column does not"), aynı düzeltme.
  new.geom_preview := ST_Force2D(
    ST_Simplify(new.geom::geometry, 0.00005)
  )::geography;
  return new;
end;
$$;

create trigger routes_before_save
  before insert or update on routes
  for each row execute function public.before_route_save();

-- CLAUDE.md kural 5: her yeni tabloda RLS, ENABLE + FORCE.
alter table routes enable row level security;
alter table routes force row level security;

-- Yayınlanmış rotalar herkese açık; taslaklar sadece sahibine görünür.
create policy "routes_select_published_or_own"
  on routes
  for select
  using (status = 'published' or creator_id = auth.uid());

create policy "routes_insert_own"
  on routes
  for insert
  with check (creator_id = auth.uid());

create policy "routes_update_own"
  on routes
  for update
  using (creator_id = auth.uid())
  with check (creator_id = auth.uid());

create policy "routes_delete_own"
  on routes
  for delete
  using (creator_id = auth.uid());

-- Ç8'de bulunan gerçek gereklilik: GRANT olmadan RLS politikaları hiç
-- değerlendirilmiyor, "permission denied for table" ile daha erken reddedilir.
--
-- [security-auditor bulgusu, YÜKSEK, düzeltildi] Tablo-seviyeli
-- `grant update` (sütun kısıtlaması olmadan) + routes_update_own politikası
-- (sadece creator_id kontrol ediyor, sütun kısıtlamıyor) birlikte, bir
-- kullanıcının KENDİ rotasındaki star_count/comment_count/completion_count/
-- hotness sütunlarını doğrudan PATCH ile istediği değere set edebilmesine
-- izin veriyordu — keşif sıralamasını (hotness) manipüle edip sahte sosyal
-- kanıt üretebilirdi. Bu sayaçlar SADECE trigger/RPC ile (yıldızlama/yorum
-- olayında, Faz 2) güncellenmeli. Sütun-seviyeli GRANT ile UPDATE'i
-- kullanıcının meşru olarak değiştirebileceği alanlara indirgiyoruz;
-- created_at/updated_at zaten kendi trigger'ıyla yönetiliyor, generated
-- sütunlar (start_point/bbox/length_m) Postgres tarafından zaten GRANT'e
-- kapalı.
--
-- [düzeltme, aynı PR] `id` ve `creator_id` de listede — sync_providers.dart
-- `.upsert(...)` kullanıyor, ve PostgREST'in ürettiği
-- `ON CONFLICT (id) DO UPDATE SET ...`, payload'daki HER sütunu (id/
-- creator_id dahil, değeri değişmese bile) SET listesine koyuyor — Postgres
-- bu sütunlarda da UPDATE ayrıcalığı arıyor (gerçek yerel Supabase'e karşı
-- doğrulandı, ilk denemede "permission denied for table routes" verdi).
-- Bu güvenli: id zaten ON CONFLICT'in eşleştirme hedefi (EXCLUDED.id her
-- zaman mevcut satırın id'siyle aynı, gerçek bir değişiklik mümkün değil);
-- creator_id ise `routes_update_own`'un `with check (creator_id =
-- auth.uid())`'i tarafından korunuyor — kullanıcı SADECE kendi uid'ini
-- yazabilir, başkasına devredemez.
grant select, insert, delete on routes to authenticated;
grant update (
  id, creator_id, title, description, categories, mode, geom, status,
  elevation_gain_m, est_duration_s
) on routes to authenticated;
grant select on routes to anon;
