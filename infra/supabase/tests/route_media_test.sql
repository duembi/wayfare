begin;
select plan(7);

-- Faz 4, Sprint 4.3 — Rota fotoğrafı/videosu.

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com');

set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
insert into public.routes (id, creator_id, title, mode, geom, status)
values
  (
    'aaaaaaaa-0000-0000-0000-000000000001',
    '11111111-1111-1111-1111-111111111111',
    'Alice yayınlanmış',
    'walk',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'published'
  ),
  (
    'aaaaaaaa-0000-0000-0000-000000000002',
    '11111111-1111-1111-1111-111111111111',
    'Alice taslak',
    'walk',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'draft'
  );

-- Bob (sahibi değil) yayınlanmış rotaya fotoğraf ekleyemez.
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
select throws_ok(
  $$ insert into route_media (route_id, storage_path)
     values ('aaaaaaaa-0000-0000-0000-000000000001', 'x/y.jpg') $$,
  'new row violates row-level security policy for table "route_media"',
  'bob, alicein rotasına fotoğraf ekleyemiyor'
);

set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
insert into route_media (route_id, storage_path, sort_order) values
  ('aaaaaaaa-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001/1.jpg', 0),
  ('aaaaaaaa-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001/2.jpg', 1),
  ('aaaaaaaa-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001/3.jpg', 2);

select is(
  (select count(*)::int from route_media where route_id = 'aaaaaaaa-0000-0000-0000-000000000001'),
  3,
  'bir rotaya 3 fotoğraf eklenebiliyor'
);

-- Bob, alicein taslağının medyasını GÖREMEZ (route_media_select_visible,
-- routes_select_published_or_own'un AYNI kuralı).
insert into route_media (route_id, storage_path)
values ('aaaaaaaa-0000-0000-0000-000000000002', 'aaaaaaaa-0000-0000-0000-000000000002/1.jpg');

set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
select is(
  (select count(*)::int from route_media where route_id = 'aaaaaaaa-0000-0000-0000-000000000002'),
  0,
  'bob, alicein taslağının fotoğraflarını GÖREMİYOR'
);

-- Bob, yayınlanmış rotanın fotoğraflarını GÖREBİLİR (herkese açık).
select is(
  (select count(*)::int from route_media where route_id = 'aaaaaaaa-0000-0000-0000-000000000001'),
  3,
  'bob, alicein YAYINLANMIŞ rotasının fotoğraflarını görebiliyor'
);

-- Bob, alicein fotoğrafını silemez — RLS eşleşen satır bulamadığından
-- sessizce 0 satır etkiler (hata FIRLATMAZ, bkz. `lives_ok`), asıl
-- doğrulama bir sonraki `is()`'te: satırlar HÂLÂ duruyor.
select lives_ok(
  $$ delete from route_media
     where route_id = 'aaaaaaaa-0000-0000-0000-000000000001' $$,
  'bobun silme denemesi hata fırlatmadan sessizce hiçbir şeyi etkilemiyor'
);
select is(
  (select count(*)::int from route_media where route_id = 'aaaaaaaa-0000-0000-0000-000000000001'),
  3,
  'silme denemesinden sonra bile 3 fotoğraf hâlâ duruyor (0 satır etkilendi)'
);

-- Rota silinince medyası da CASCADE ile siliniyor.
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
delete from routes where id = 'aaaaaaaa-0000-0000-0000-000000000001';

select is(
  (select count(*)::int from route_media where route_id = 'aaaaaaaa-0000-0000-0000-000000000001'),
  0,
  'rota silinince route_media satırları CASCADE ile siliniyor (DB '
  'seviyesinde — Storage''daki GERÇEK dosyaların silinmesi ayrı bir '
  'mesele, bkz. docs/backlog.md)'
);

select * from finish();
rollback;
