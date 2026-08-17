-- Keşif sorgusu (Sprint 2.1) — docs/01_MIMARI_VE_TEKNOLOJI.md §2.1 "kalp
-- sorgu"nun bire bir uygulaması. RPC olarak yazıldı çünkü PostgREST'in
-- `.from()` filtre sözdizimi `ST_DWithin` gibi PostGIS fonksiyonlarını
-- desteklemiyor (repodaki ilk `.rpc()` çağrısı olacak).
--
-- `hotness DESC, created_at DESC` ile sıralar ama `hotness` şu an HERKESTE
-- 0 — wilson_lower_bound(star_count, view_count) × time_decay(age_hours)
-- formülü ve onu saatte bir güncelleyen pg_cron job'ı BİLEREK burada değil,
-- Sprint 2.2'de (yıldızlama ile birlikte) yazılacak: `star_count` ancak o
-- zaman anlamlı veri almaya başlayacak, `view_count` sütunu da hiç yok.
-- Şimdiden tam formülü kurmak, girdileri hep 0 olan bir hesaplama yazmak
-- olurdu — bu yüzden `created_at DESC` ikincil sıralaması pratik bir
-- "yeni rota üstte" davranışı sağlıyor, gerçek skor 2.2'de gelecek.
create or replace function public.discover_routes(
  p_lng double precision,
  p_lat double precision,
  p_mode travel_mode default null,
  p_categories route_category[] default null,
  p_radius_m double precision default 15000,
  p_limit int default 20,
  p_offset int default 0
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
    r.created_at
  from public.routes r,
       lateral (
         select ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography as origin
       ) o
  where
    -- [KRİTİK — RLS'ten BAĞIMSIZ olarak açıkça gerekli] routes_select_own_or_published
    -- politikası bir kullanıcının KENDİ taslaklarını görmesine izin veriyor —
    -- bu doğru (rota düzenleyicisi için), ama bu fonksiyon SADECE keşif
    -- listesi için var; çağıran kendi taslağının sahibi olsa bile draft'lar
    -- asla sonuçta görünmemeli. RLS'e güvenip bu satırı atlamak
    -- 0003_routes.sql'deki geom-budama bypass'ıyla AYNI SINIFTAN bir hata
    -- olurdu (bkz. o dosyanın kendi yorumu) — pgTAP testi bunu regresyon
    -- olarak doğruluyor.
    r.status = 'published'
    and (p_mode is null or r.mode = p_mode)
    and (p_categories is null or r.categories && p_categories)
    -- ST_DWithin, ST_Distance < x'ten FARKLI olarak GIST indeksini kullanır
    -- (bkz. docs/01_MIMARI_VE_TEKNOLOJI.md §2.1) — routes_start_gix burada.
    and ST_DWithin(r.start_point, o.origin, p_radius_m)
  order by r.hotness desc, r.created_at desc
  limit p_limit
  offset p_offset;
$$;

-- select on routes zaten hem authenticated hem anon'a açık (0003_routes.sql)
-- — fonksiyon da aynı erişim seviyesini yansıtıyor, giriş yapmadan keşif
-- listesine göz atmak (auth zorunlu tutulmadıkça) mümkün olsun diye.
grant execute on function public.discover_routes to authenticated, anon;
