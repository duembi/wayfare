begin;
select plan(6);

-- Faz 5, Sprint 5.4'ün tamamlanışı — moderatörlerin AI taslaklarını
-- görüp yayınlayabilmesi. Bkz. infra/supabase/migrations/0021_ai_draft_moderation.sql.

insert into auth.users (id, email) values
  ('33333333-3333-3333-3333-333333333333', 'carol@example.com'),
  ('99999999-9999-9999-9999-999999999998', 'mod2@example.com');

update profiles set role = 'moderator'
  where id = '99999999-9999-9999-9999-999999999998';

set local role service_role;
insert into public.pois (id, source, osm_type, osm_id, category, name, location, tags)
values (
  'dddddddd-0000-0000-0000-000000000001', 'osm', 'node', 8000001, 'cafe',
  'Test Kafe', 'SRID=4326;POINT(32.80 39.80)', '{}'
);
insert into public.routes (id, creator_id, title, mode, geom, status, source)
values (
  'aaaaaaaa-0000-0000-0000-000000000096',
  '00000000-0000-0000-0000-000000000001',
  'AI taslağı — moderasyon testi',
  'walk',
  'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.801 39.801 0)',
  'draft',
  'ai'
);
insert into public.route_ai_pois (route_id, poi_id, visit_order)
values ('aaaaaaaa-0000-0000-0000-000000000096', 'dddddddd-0000-0000-0000-000000000001', 0);

-- Sıradan bir kullanıcı (Carol) — AI taslağını GÖREMEZ.
set local role authenticated;
set local "request.jwt.claim.sub" = '33333333-3333-3333-3333-333333333333';
select is(
  (select count(*)::int from public.routes where id = 'aaaaaaaa-0000-0000-0000-000000000096'),
  0,
  'sıradan bir kullanıcı AI taslağını GÖRMÜYOR'
);

-- Moderatör GÖREBİLİR.
set local "request.jwt.claim.sub" = '99999999-9999-9999-9999-999999999998';
select is(
  (select count(*)::int from public.routes where id = 'aaaaaaaa-0000-0000-0000-000000000096'),
  1,
  'moderatör AI taslağını GÖREBİLİYOR'
);

select is(
  (select count(*)::int from public.route_ai_pois where route_id = 'aaaaaaaa-0000-0000-0000-000000000096'),
  1,
  'moderatör taslağın POI listesini de görebiliyor'
);

-- Moderatör onaylayınca (published) durum GERÇEKTEN değişiyor.
update public.routes set status = 'published'
  where id = 'aaaaaaaa-0000-0000-0000-000000000096';

select is(
  (select status from public.routes where id = 'aaaaaaaa-0000-0000-0000-000000000096'),
  'published',
  'moderatör taslağı published''e çevirebiliyor'
);

-- Yayınlandıktan sonra artık normal kullanıcılara da görünür (routes_
-- select_published_or_own zaten kapsıyor, AYRI bir madde ama zincir
-- doğru çalıştığını göstermek için).
set local "request.jwt.claim.sub" = '33333333-3333-3333-3333-333333333333';
select is(
  (select count(*)::int from public.routes where id = 'aaaaaaaa-0000-0000-0000-000000000096'),
  1,
  'yayınlanan AI rotası artık sıradan kullanıcıya da görünüyor'
);

-- Moderatör AYNI politikayla (hâlâ 'draft' durumundaki) bir BAŞKA AI
-- taslağının status'unu KEYFİ bir değere (ör. 'flagged') ÇEVİREMİYOR —
-- with check SADECE published/removed'a izin veriyor (USING'in EŞLEŞTİĞİ
-- ama with check'in REDDETTİĞİ durum — önceki testten FARKLI olarak
-- burada satır hâlâ 'draft', engelleme with check'ten geliyor).
set local role service_role;
insert into public.routes (id, creator_id, title, mode, geom, status, source)
values (
  'aaaaaaaa-0000-0000-0000-000000000095',
  '00000000-0000-0000-0000-000000000001',
  'AI taslağı — ikinci', 'walk',
  'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.801 39.801 0)', 'draft', 'ai'
);

set local role authenticated;
set local "request.jwt.claim.sub" = '99999999-9999-9999-9999-999999999998';
select throws_ok(
  $$ update public.routes set status = 'flagged'
     where id = 'aaaaaaaa-0000-0000-0000-000000000095' $$,
  'new row violates row-level security policy for table "routes"',
  'moderatör bir AI taslağını published/removed DIŞINDA bir status''a çeviremiyor'
);

select * from finish();
rollback;
