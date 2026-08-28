begin;
select plan(4);

-- Backlog: "hotness'ın TAM formülü uygulanmadı" — 0008_route_view_count.sql
-- bunu wilson_lower_bound(star_count, view_count) ile genişletti. Bu test
-- (1) view_count sayacının GERÇEKTEN arttığını, (2) sadece yayınlanmış
-- rotalarda sayıldığını, (3) wilson_lower_bound'un temel davranışını ve
-- (4) recompute_route_hotness'ın artık view_count'a GERÇEKTEN duyarlı
-- olduğunu (aynı star_count, farklı view_count -> farklı hotness)
-- doğruluyor.

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com');

set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';

insert into public.routes (id, creator_id, title, mode, categories, geom, status)
values
  (
    'aaaaaaaa-0000-0000-0000-000000000001',
    '11111111-1111-1111-1111-111111111111',
    'Alice yayınlanmış',
    'walk',
    '{nature}',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'published'
  ),
  (
    'aaaaaaaa-0000-0000-0000-000000000002',
    '11111111-1111-1111-1111-111111111111',
    'Alice taslak',
    'walk',
    '{nature}',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'draft'
  );

select public.increment_route_view('aaaaaaaa-0000-0000-0000-000000000001');
select public.increment_route_view('aaaaaaaa-0000-0000-0000-000000000001');

select is(
  (select view_count from routes where id = 'aaaaaaaa-0000-0000-0000-000000000001'),
  2,
  'increment_route_view iki kez çağrılınca view_count 2 oluyor'
);

select public.increment_route_view('aaaaaaaa-0000-0000-0000-000000000002');

select is(
  (select view_count from routes where id = 'aaaaaaaa-0000-0000-0000-000000000002'),
  0,
  'increment_route_view TASLAK bir rotada view_count''u ARTIRMIYOR'
);

select is(
  wilson_lower_bound(0, 0),
  0::double precision,
  'wilson_lower_bound(0, 0) sıfır bölmeden 0 döner'
);

-- Aynı star_count (5), FARKLI view_count (10 vs 1000) — düşük oranlı
-- (5/1000) rotanın Wilson skoru, dolayısıyla hotness'ı, yüksek oranlıdan
-- (5/10) KESİNLİKLE düşük olmalı. Bu, Sprint 2.1'in basitleştirilmiş
-- formülünün (SADECE star_count'a bakan) YAKALAYAMAYACAĞI bir fark —
-- gerçek regresyon testi.
insert into public.routes (id, creator_id, title, mode, categories, geom, status, star_count, view_count)
values
  (
    'aaaaaaaa-0000-0000-0000-000000000003',
    '11111111-1111-1111-1111-111111111111',
    'Yüksek oranlı',
    'walk',
    '{nature}',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'published',
    5,
    10
  ),
  (
    'aaaaaaaa-0000-0000-0000-000000000004',
    '11111111-1111-1111-1111-111111111111',
    'Düşük oranlı',
    'walk',
    '{nature}',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'published',
    5,
    1000
  );

select public.recompute_route_hotness();

select ok(
  (select hotness from routes where id = 'aaaaaaaa-0000-0000-0000-000000000003')
  >
  (select hotness from routes where id = 'aaaaaaaa-0000-0000-0000-000000000004'),
  'aynı star_count''ta, DÜŞÜK view_count (yüksek yıldız ORANI) daha '
  'YÜKSEK hotness üretiyor — view_count artık hesaba GERÇEKTEN giriyor'
);

select * from finish();
rollback;
