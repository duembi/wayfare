-- Backlog: "discover_routes basit LIMIT/OFFSET sayfalama kullanıyor" —
-- mevcut veri hacminde sorun değildi ama OFFSET büyüdükçe Postgres
-- atlanan satırları hâlâ TARAYIP atmak zorunda kalıyor (pahalılaşan bir
-- desen). Bu migration `discover_routes`'u keyset (cursor tabanlı)
-- sayfalamaya geçiriyor: `p_offset` yerine son görülen satırın
-- (hotness, created_at, id) üçlüsü `p_cursor_*` parametreleriyle verilir,
-- sonraki sayfa `WHERE (hotness, created_at, id) < (cursor...)` ile
-- doğrudan doğru satırdan başlar.
--
-- `order by hotness desc, created_at desc`'e ÜÇÜNCÜ bir sütun (`id desc`)
-- eklendi — bu, keyset'in GEREKTİRDİĞİ tam determinizm için şart: eski
-- OFFSET sürümünde hotness+created_at eşitliği olan satırlar arasında
-- keyfi bir sıra sorun değildi (her sayfa yine de "bir sonraki N satır"ı
-- alıyordu), ama keyset'te bu eşitlik durumunda tutarlı bir tie-break
-- olmazsa bir satır iki sayfada birden görünebilir ya da hiç görünmeyebilir.
drop function if exists public.discover_routes(
  double precision, double precision, travel_mode, route_category[],
  double precision, int, int
);

create or replace function public.discover_routes(
  p_lng double precision,
  p_lat double precision,
  p_mode travel_mode default null,
  p_categories route_category[] default null,
  p_radius_m double precision default 15000,
  p_limit int default 20,
  p_cursor_hotness double precision default null,
  p_cursor_created_at timestamptz default null,
  p_cursor_id uuid default null
)
returns table (
  id uuid,
  title text,
  categories route_category[],
  mode travel_mode,
  length_m double precision,
  est_duration_s integer,
  elevation_gain_m double precision,
  star_count integer,
  comment_count integer,
  completion_count integer,
  distance_m double precision,
  preview_geojson text,
  hotness double precision,
  created_at timestamptz
)
language sql
stable
as $$
  select
    r.id,
    r.title,
    r.categories,
    r.mode,
    r.length_m,
    r.est_duration_s,
    r.elevation_gain_m,
    r.star_count,
    r.comment_count,
    r.completion_count,
    ST_Distance(r.start_point, o.origin) as distance_m,
    ST_AsGeoJSON(r.geom_preview) as preview_geojson,
    r.hotness,
    r.created_at
  from public.routes r,
       lateral (
         select ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography as origin
       ) o
  where
    -- bkz. 0004_discover_routes.sql'in AYNI satırının gerekçesi — RLS'ten
    -- BAĞIMSIZ olarak taslakları açıkça dışarıda bırak.
    r.status = 'published'
    and (p_mode is null or r.mode = p_mode)
    and (p_categories is null or r.categories && p_categories)
    and ST_DWithin(r.start_point, o.origin, p_radius_m)
    and not exists (
      select 1 from user_blocks b
      where b.blocker_id = (select auth.uid()) and b.blocked_id = r.creator_id
    )
    and (
      p_cursor_hotness is null
      or (r.hotness, r.created_at, r.id)
         < (p_cursor_hotness, p_cursor_created_at, p_cursor_id)
    )
  order by r.hotness desc, r.created_at desc, r.id desc
  limit p_limit;
$$;

grant execute on function public.discover_routes to authenticated, anon;

-- Yeni üç-sütunlu sıralamayı GERÇEKTEN indeksten karşılamak için —
-- eski routes_hotness_idx (sadece hotness) ORDER BY'ın created_at/id
-- kısmını hâlâ bir sıralama adımına bırakıyordu.
drop index if exists routes_hotness_idx;
create index routes_hotness_created_id_idx
  on routes (hotness desc, created_at desc, id desc)
  where status = 'published';
