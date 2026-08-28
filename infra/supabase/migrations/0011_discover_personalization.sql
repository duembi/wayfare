-- Faz 4, Sprint 4.2 — Akış + kişiselleştirme skorunun tamamlanması. Bkz.
-- docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2b > Sprint 4.2, docs/backlog.md
-- "Kişiselleştirme skoru uygulanmadı" (docs/01_MIMARI_VE_TEKNOLOJI.md §2.2):
--   final = 0.5×hotness + 0.3×proximity_score + 0.2×affinity_score
-- Sprint 4.1'in follows tablosu artık var, bu yüzden affinity_score GERÇEK
-- bir girdiye sahip (çağıran rota sahibini takip ediyor mu) — daha önce
-- (Sprint 2.1/2.2) bu madde bilerek atlanmıştı çünkü affinity_score'un
-- girdisi hiç yoktu.

-- ============================================================
-- 1. Ağırlıklar config'ten okunabilir olsun (spec'in kendi isteği: "A/B
--    test edilebilir"). Herkese açık, salt-okunur — hassas veri değil.
-- ============================================================
create table app_config (
  key text primary key,
  value double precision not null
);

alter table app_config enable row level security;
alter table app_config force row level security;

create policy "app_config_select_all"
  on app_config
  for select
  using (true);

grant select on app_config to authenticated, anon;

insert into app_config (key, value) values
  ('discover_score_weight_hotness', 0.5),
  ('discover_score_weight_proximity', 0.3),
  ('discover_score_weight_affinity', 0.2);

-- ============================================================
-- 2. discover_routes'u final_score ile yeniden tanımla.
-- ============================================================
--
-- proximity_score: 1 (origin'de) -> 0 (p_radius_m sınırında) arasında
-- doğrusal — zaten ST_DWithin(r.start_point, o.origin, p_radius_m) filtresi
-- distance_m'i [0, p_radius_m] aralığına GARANTİ ettiğinden ekstra bir
-- clamp'a gerek yok (p_radius_m sıfır olamaz, GREATEST ile bölme-sıfıra
-- karşı yine de korunuyor).
--
-- affinity_score: ikili (0/1) — çağıran rota sahibini takip ediyor mu.
-- docs'un kendi formülü bunun ötesinde bir ayrım (ör. karşılıklı takip,
-- yakınlık derecesi) İSTEMİYOR, spekülatif bir zenginleştirme eklenmedi.
--
-- [KRİTİK — keyset sayfalama etkisi] final_score, ARTIK `p_lng/p_lat`
-- (proximity) ve ÇAĞIRANIN kimliği (affinity) GİBİ SORGUYA ÖZGÜ
-- girdilere bağlı — routes.hotness'ın aksine ÖNCEDEN hesaplanıp saklanan
-- bir sütun DEĞİL, her çağrıda YENİDEN hesaplanıyor. Bu yüzden keyset
-- cursor'ı artık ham `hotness` DEĞİL, bu hesaplanan `final_score`'u
-- taşımalı (bkz. `p_cursor_score` — `0007`'deki `p_cursor_hotness`'ın
-- YERİNİ ALIYOR, aynı isimde tutmak yanıltıcı olurdu) — aksi halde bir
-- sonraki sayfa isteği, İLK sayfanın GERÇEKTE sıralandığı skorla değil,
-- eski ham hotness'la karşılaştırma yapardı.
drop function if exists public.discover_routes(
  double precision, double precision, travel_mode, route_category[],
  double precision, int, double precision, timestamptz, uuid
);

create or replace function public.discover_routes(
  p_lng double precision,
  p_lat double precision,
  p_mode travel_mode default null,
  p_categories route_category[] default null,
  p_radius_m double precision default 15000,
  p_limit int default 20,
  p_cursor_score double precision default null,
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
  final_score double precision,
  created_at timestamptz
)
language sql
stable
as $$
  with weights as (
    select
      max(value) filter (where key = 'discover_score_weight_hotness') as w_hotness,
      max(value) filter (where key = 'discover_score_weight_proximity') as w_proximity,
      max(value) filter (where key = 'discover_score_weight_affinity') as w_affinity
    from app_config
  ),
  base as (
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
      r.creator_id,
      r.created_at
    from public.routes r,
         lateral (
           select ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography as origin
         ) o
    where
      -- bkz. 0004_discover_routes.sql'in AYNI satırının gerekçesi.
      r.status = 'published'
      and (p_mode is null or r.mode = p_mode)
      and (p_categories is null or r.categories && p_categories)
      and ST_DWithin(r.start_point, o.origin, p_radius_m)
      and not exists (
        select 1 from user_blocks b
        where b.blocker_id = (select auth.uid()) and b.blocked_id = r.creator_id
      )
  ),
  scored as (
    select
      base.*,
      (
        weights.w_hotness * base.hotness
        + weights.w_proximity * greatest(
            0,
            1 - base.distance_m / greatest(p_radius_m, 1)
          )
        + weights.w_affinity * case
            when exists (
              select 1 from follows f
              where f.follower_id = (select auth.uid())
                and f.followed_id = base.creator_id
            ) then 1
            else 0
          end
      ) as final_score
    from base, weights
  )
  select
    scored.id,
    scored.title,
    scored.categories,
    scored.mode,
    scored.length_m,
    scored.est_duration_s,
    scored.elevation_gain_m,
    scored.star_count,
    scored.comment_count,
    scored.completion_count,
    scored.distance_m,
    scored.preview_geojson,
    scored.hotness,
    scored.final_score,
    scored.created_at
  from scored
  where
    p_cursor_score is null
    or (scored.final_score, scored.created_at, scored.id)
       < (p_cursor_score, p_cursor_created_at, p_cursor_id)
  order by scored.final_score desc, scored.created_at desc, scored.id desc
  limit p_limit;
$$;

grant execute on function public.discover_routes to authenticated, anon;
