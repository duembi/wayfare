begin;
select plan(16);

-- Test kullanıcıları.
insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com');

-- Alice: bir yayınlanmış rota (kendi rotasını yıldızlayamama testi için).
set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
insert into public.routes (id, creator_id, title, mode, geom, status)
values (
  'aaaaaaaa-0000-0000-0000-000000000001',
  '11111111-1111-1111-1111-111111111111',
  'Alice''in rotası',
  'walk',
  'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
  'published'
);

-- Bob: bir yayınlanmış + bir taslak rota (taslak yıldızlanamama testi için).
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
insert into public.routes (id, creator_id, title, mode, geom, status)
values
  (
    'bbbbbbbb-0000-0000-0000-000000000001',
    '22222222-2222-2222-2222-222222222222',
    'Bob''un rotası',
    'walk',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'published'
  ),
  (
    'bbbbbbbb-0000-0000-0000-000000000002',
    '22222222-2222-2222-2222-222222222222',
    'Bob''un taslağı',
    'walk',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'draft'
  );

-- ============================================================
-- Yıldızlama
-- ============================================================
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';

select throws_ok(
  $$ insert into route_stars (route_id, user_id)
     values ('aaaaaaaa-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111') $$,
  'new row violates row-level security policy for table "route_stars"',
  'alice kendi rotasını yıldızlayamıyor'
);

select throws_ok(
  $$ insert into route_stars (route_id, user_id)
     values ('bbbbbbbb-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111') $$,
  'new row violates row-level security policy for table "route_stars"',
  'alice bir taslağı yıldızlayamıyor'
);

insert into route_stars (route_id, user_id)
values ('bbbbbbbb-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111');

select is(
  (select star_count from routes where id = 'bbbbbbbb-0000-0000-0000-000000000001'),
  1,
  'yıldızlama sonrası star_count trigger ile 1''e çıktı'
);

delete from route_stars
  where route_id = 'bbbbbbbb-0000-0000-0000-000000000001'
    and user_id = '11111111-1111-1111-1111-111111111111';

select is(
  (select star_count from routes where id = 'bbbbbbbb-0000-0000-0000-000000000001'),
  0,
  'yıldızı geri çekince star_count trigger ile 0''a döndü'
);

-- ============================================================
-- Yorumlar
-- ============================================================

insert into route_comments (route_id, author_id, body)
values ('bbbbbbbb-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'harika rota!');

select is(
  (select comment_count from routes where id = 'bbbbbbbb-0000-0000-0000-000000000001'),
  1,
  'yorum sonrası comment_count trigger ile 1''e çıktı'
);

select throws_ok(
  $$ insert into route_comments (route_id, author_id, body)
     values ('bbbbbbbb-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'x') $$,
  'new row violates row-level security policy for table "route_comments"',
  'alice bir taslağa yorum yapamıyor'
);

update route_comments set body = 'düzeltildi: harika rota!'
  where route_id = 'bbbbbbbb-0000-0000-0000-000000000001'
    and author_id = '11111111-1111-1111-1111-111111111111';

select is(
  (select body from route_comments where author_id = '11111111-1111-1111-1111-111111111111'),
  'düzeltildi: harika rota!',
  'alice kendi yorumunun body''sini güncelleyebiliyor'
);

delete from route_comments
  where route_id = 'bbbbbbbb-0000-0000-0000-000000000001'
    and author_id = '11111111-1111-1111-1111-111111111111';

select is(
  (select comment_count from routes where id = 'bbbbbbbb-0000-0000-0000-000000000001'),
  0,
  'yorumu silince comment_count trigger ile 0''a döndü'
);

-- ============================================================
-- Rapor
-- ============================================================

insert into reports (reporter_id, target_type, target_id, reason)
values (
  '11111111-1111-1111-1111-111111111111',
  'route',
  'bbbbbbbb-0000-0000-0000-000000000001',
  'uygunsuz içerik'
);

select is(
  (select count(*)::int from reports where reporter_id = '11111111-1111-1111-1111-111111111111'),
  1,
  'alice bir rapor oluşturabiliyor'
);

select throws_like(
  $$ update reports set reason = 'değiştirildi'
     where reporter_id = '11111111-1111-1111-1111-111111111111' $$,
  '%permission denied%',
  'raporlar audit kaydı — alice kendi raporunu bile UPDATE edemiyor'
);

-- ============================================================
-- Engelleme
-- ============================================================

select throws_ok(
  $$ insert into user_blocks (blocker_id, blocked_id)
     values ('11111111-1111-1111-1111-111111111111', '11111111-1111-1111-1111-111111111111') $$,
  'new row for relation "user_blocks" violates check constraint "user_blocks_check"',
  'alice kendini engelleyemiyor'
);

insert into user_blocks (blocker_id, blocked_id)
values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222');

-- [KRİTİK] Engelledikten sonra bob'un yayınlanmış rotası alice'in keşif
-- listesinde ARTIK GÖRÜNMEMELİ.
select is(
  (
    select count(*)::int from discover_routes(29.0, 41.0, p_radius_m := 500000)
    where id = 'bbbbbbbb-0000-0000-0000-000000000001'
  ),
  0,
  'engellenen kullanıcının rotası discover_routes''ta artık görünmüyor'
);

-- [KRİTİK] Bob yeni bir yorum yapsa bile alice onu göremiyor (RLS'in
-- route_comments_select_visible politikası).
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
insert into route_comments (route_id, author_id, body)
values ('bbbbbbbb-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'bob''un yorumu');

set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select is(
  (select count(*)::int from route_comments where author_id = '22222222-2222-2222-2222-222222222222'),
  0,
  'engellenen kullanıcının yorumu alice''e görünmüyor'
);

-- [ORTA — güvenlik denetimi bulgusu, 0006_block_enforcement.sql'de
-- düzeltildi, regresyon testi] Engelleme sadece OKUMA yönünde değil YAZMA
-- yönünde de uygulanmalı: alice bob'u engellemişse, bob artık alice'in
-- rotasını yıldızlayamamalı/yorum yapamamalı — bu, düzeltmeden ÖNCE hiçbir
-- RLS politikası tarafından durdurulmuyordu.
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';

select throws_ok(
  $$ insert into route_stars (route_id, user_id)
     values ('aaaaaaaa-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222') $$,
  'new row violates row-level security policy for table "route_stars"',
  'alice tarafından engellenen bob, alice''in rotasını yıldızlayamıyor'
);

select throws_ok(
  $$ insert into route_comments (route_id, author_id, body)
     values ('aaaaaaaa-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'x') $$,
  'new row violates row-level security policy for table "route_comments"',
  'alice tarafından engellenen bob, alice''in rotasına yorum yapamıyor'
);

set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';

-- ============================================================
-- Hotness (Sprint 2.1'de iskeletti — bu sprint gerçek girdi üretiyor)
-- ============================================================

-- 0008_route_view_count.sql'den beri hotness wilson_lower_bound(star_count,
-- view_count) kullanıyor — bir yıldız, karşılık gelen bir GÖRÜNTÜLEME
-- olmadan (view_count=0) Wilson'da anlamlı bir oran üretemez (bkz. o
-- migration'ın `wilson_lower_bound`'undaki `p_total <= 0 -> 0` case'i),
-- tam da gerçek bir kullanıcının önce rotayı AÇIP sonra yıldızlamasıyla
-- eşleşen sıra.
select public.increment_route_view('bbbbbbbb-0000-0000-0000-000000000001');
insert into route_stars (route_id, user_id)
values ('bbbbbbbb-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111');

select public.recompute_route_hotness();

select ok(
  (select hotness from routes where id = 'bbbbbbbb-0000-0000-0000-000000000001') > 0,
  'recompute_route_hotness(), görüntülenip yıldız alan rotanın hotness''ını '
  'sıfırın üstüne çıkarıyor'
);

select * from finish();
rollback;
