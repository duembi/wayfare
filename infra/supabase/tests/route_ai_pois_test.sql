begin;
select plan(4);

-- Faz 5, Sprint 5.4 — route_ai_pois. Bkz.
-- infra/supabase/migrations/0019_route_ai_pois.sql.

set local role service_role;

insert into public.pois (id, source, osm_type, osm_id, category, name, location, tags)
values (
  'bbbbbbbb-0000-0000-0000-000000000001', 'osm', 'node', 7000001, 'museum',
  'Test Müzesi', 'SRID=4326;POINT(32.80 39.80)', '{}'
);

insert into public.routes (id, creator_id, title, mode, geom, status, source)
values (
  'aaaaaaaa-0000-0000-0000-000000000097',
  '00000000-0000-0000-0000-000000000001',
  'AI taslağı — test',
  'walk',
  'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.801 39.801 0)',
  'draft',
  'ai'
);

insert into public.route_ai_pois (route_id, poi_id, visit_order)
values ('aaaaaaaa-0000-0000-0000-000000000097', 'bbbbbbbb-0000-0000-0000-000000000001', 0);

select is(
  (select count(*)::int from public.route_ai_pois where route_id = 'aaaaaaaa-0000-0000-0000-000000000097'),
  1,
  'service_role bir AI rotasına POI bağlantısı ekleyebiliyor'
);

-- Taslak (draft) durumdayken, gerçek sahibi olmayan (AI sistem hesabı,
-- hiçbir gerçek auth.uid()'e eşit olamaz) bir kullanıcı listeyi GÖREMEZ —
-- bkz. migration'ın "BİLİNEN SONUÇ" notu.
set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select is(
  (select count(*)::int from public.route_ai_pois where route_id = 'aaaaaaaa-0000-0000-0000-000000000097'),
  0,
  'taslak (draft) bir AI rotasının POI listesi normal bir kullanıcıya GÖRÜNMÜYOR'
);

-- Yayınlanınca herkese açılıyor.
set local role service_role;
update public.routes set status = 'published' where id = 'aaaaaaaa-0000-0000-0000-000000000097';

set local role authenticated;
select is(
  (select count(*)::int from public.route_ai_pois where route_id = 'aaaaaaaa-0000-0000-0000-000000000097'),
  1,
  'yayınlanmış bir AI rotasının POI listesi herkese görünüyor'
);

select throws_ok(
  $$ insert into public.route_ai_pois (route_id, poi_id, visit_order)
     values ('aaaaaaaa-0000-0000-0000-000000000097', 'bbbbbbbb-0000-0000-0000-000000000001', 1) $$,
  'permission denied for table route_ai_pois',
  'authenticated rolü route_ai_pois''e yazamıyor (sadece service_role)'
);

select * from finish();
rollback;
