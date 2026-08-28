begin;
select plan(4);

-- Faz 4, Sprint 4.2 — kişiselleştirme skoru
-- (docs/01_MIMARI_VE_TEKNOLOJI.md §2.2: final = 0.5×hotness + 0.3×
-- proximity_score + 0.2×affinity_score, bkz. 0011_discover_
-- personalization.sql).

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com'),
  ('33333333-3333-3333-3333-333333333333', 'carol@example.com');

-- Bob ve Carol'ın AYNI konumda, AYNI hotness'ta (varsayılan 0) iki
-- rotası — TEK fark: alice sadece bob'u takip ediyor.
set local role authenticated;
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
insert into public.routes (id, creator_id, title, mode, geom, status)
values (
  'bbbbbbbb-0000-0000-0000-000000000001',
  '22222222-2222-2222-2222-222222222222',
  'Bob rotası',
  'walk',
  'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
  'published'
);

set local "request.jwt.claim.sub" = '33333333-3333-3333-3333-333333333333';
insert into public.routes (id, creator_id, title, mode, geom, status)
values (
  'cccccccc-0000-0000-0000-000000000001',
  '33333333-3333-3333-3333-333333333333',
  'Carol rotası',
  'walk',
  'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
  'published'
);

set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
insert into follows (follower_id, followed_id)
values ('11111111-1111-1111-1111-111111111111',
        '22222222-2222-2222-2222-222222222222');

-- Bob'un final_score'u Carol'unkinden YÜKSEK olmalı — SADECE affinity
-- farkı yüzünden (hotness/proximity ikisinde de AYNI).
select ok(
  (
    select final_score from discover_routes(29.0, 41.0, p_radius_m := 500000)
    where id = 'bbbbbbbb-0000-0000-0000-000000000001'
  )
  >
  (
    select final_score from discover_routes(29.0, 41.0, p_radius_m := 500000)
    where id = 'cccccccc-0000-0000-0000-000000000001'
  ),
  'takip edilen bobun rotası, AYNI hotness/mesafede takip edilmeyen '
  'carolunkinden YÜKSEK final_score alıyor'
);

-- Ağırlık farkı gerçekten 0.2 (discover_score_weight_affinity) kadar —
-- elle hesapla ve karşılaştır (hotness=0, proximity AYNI olduğundan fark
-- SADECE affinity terimi kadar olmalı).
select is(
  (
    select final_score from discover_routes(29.0, 41.0, p_radius_m := 500000)
    where id = 'bbbbbbbb-0000-0000-0000-000000000001'
  )
  -
  (
    select final_score from discover_routes(29.0, 41.0, p_radius_m := 500000)
    where id = 'cccccccc-0000-0000-0000-000000000001'
  ),
  (select value from app_config where key = 'discover_score_weight_affinity'),
  'fark TAM OLARAK discover_score_weight_affinity ağırlığı kadar'
);

-- Keyset sayfalama final_score'a göre çalışıyor — sayfa 1 (limit=1) +
-- imleçle sayfa 2, ikisi TAM 2 benzersiz rotayı kapsıyor.
select is(
  (
    with page1 as (
      select id, final_score, created_at
      from discover_routes(29.0, 41.0, p_radius_m := 500000, p_limit := 1)
    ),
    page2 as (
      select id
      from discover_routes(
        29.0, 41.0, p_radius_m := 500000, p_limit := 10,
        p_cursor_score := (select final_score from page1),
        p_cursor_created_at := (select created_at from page1),
        p_cursor_id := (select id from page1)
      )
    )
    select count(distinct id)::int from (
      select id from page1 union all select id from page2
    ) combined
  ),
  2,
  'final_score''a göre keyset sayfalama TAM 2 benzersiz rotayı kapsıyor'
);

-- Grant/erişim doğrulaması: anon rolü de app_config'i okuyabiliyor.
reset role;
set local role anon;
select lives_ok(
  $$ select value from app_config where key = 'discover_score_weight_hotness' $$,
  'anon rolü app_config''i sorgulayabiliyor'
);

select * from finish();
rollback;
