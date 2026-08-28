-- Faz 4, Sprint 4.2 — Akış (takip edilenlerin aktivitesi). Bkz.
-- docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2b > Sprint 4.2.
--
-- discover_routes'un AKSİNE bu bir keşif/sıralama sorgusu DEĞİL —
-- kronolojik bir aktivite akışı (`created_at desc`), kişiselleştirme
-- skoru burada ANLAMSIZ (zaten SADECE takip edilenlerin rotaları,
-- "kime öncelik ver" sorusu yok). `p_lng`/`p_lat` SADECE
-- `RouteSummaryCard`'ın (discovery ekranından TEKRAR KULLANILAN) zaten
-- gösterdiği "uzaklık" metriğini hesaplamak için var, filtreleme/sıralama
-- amaçlı DEĞİL.
create or replace function public.get_following_feed(
  p_lng double precision,
  p_lat double precision,
  p_limit int default 20,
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
    r.status = 'published'
    and r.creator_id in (
      select f.followed_id from follows f
      where f.follower_id = (select auth.uid())
    )
    -- bkz. discover_routes'un AYNI satırının gerekçesi — RLS'ten BAĞIMSIZ
    -- olarak açıkça gerekli, engellenen birinin rotası AKIŞTA da
    -- görünmemeli (`follows_insert_own` yeni bir takibi engelliyor ama
    -- var olan bir takip + SONRADAN engelleme durumunu temizlemiyor,
    -- bkz. docs/backlog.md > Faz 4, Sprint 4.1).
    and not exists (
      select 1 from user_blocks b
      where b.blocker_id = (select auth.uid()) and b.blocked_id = r.creator_id
    )
    and (
      p_cursor_created_at is null
      or (r.created_at, r.id) < (p_cursor_created_at, p_cursor_id)
    )
  order by r.created_at desc, r.id desc
  limit p_limit;
$$;

-- Giriş yapmamış (anon) bir kullanıcının takip ettiği kimse OLAMAZ
-- (follows.follower_id bir auth.users satırı gerektirir) — yine de
-- discover_routes'la TUTARLILIK için authenticated+anon'a grant
-- veriliyor, anon çağrısı zaten hep boş sonuç döner.
grant execute on function public.get_following_feed to authenticated, anon;
