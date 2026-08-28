begin;
select plan(14);

-- Faz 4, Sprint 4.5 — Push bildirimleri (ADR-0009).

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com'),
  ('33333333-3333-3333-3333-333333333333', 'carol@example.com');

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

-- ============================================================
-- push_tokens — RLS.
-- ============================================================

insert into push_tokens (user_id, token, platform)
values ('11111111-1111-1111-1111-111111111111', 'token-alice-1', 'android');

select is(
  (select count(*)::int from push_tokens where user_id = '11111111-1111-1111-1111-111111111111'),
  1,
  'alice kendi token''ını ekleyebiliyor'
);

select throws_ok(
  $$ insert into push_tokens (user_id, token, platform)
     values ('22222222-2222-2222-2222-222222222222', 'token-bob-fake', 'android') $$,
  'new row violates row-level security policy for table "push_tokens"',
  'alice, bob adına token ekleyemiyor'
);

set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
select is(
  (select count(*)::int from push_tokens where user_id = '11111111-1111-1111-1111-111111111111'),
  0,
  'bob, alice''in token''ını göremiyor (select_own RLS)'
);

-- ============================================================
-- Yeni takipçi bildirimi.
-- ============================================================

insert into follows (follower_id, followed_id)
values ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111');

-- Satırın gerçekten oluştuğunu RLS'ten bağımsız (superuser) doğrula —
-- notifications_select_own zaten bob'un başkasına giden bildirimi
-- GÖRMEMESİ gerektiğinden, bob rolündeyken bu sorgu her zaman 0 dönerdi.
reset role;
select is(
  (select count(*)::int from notifications
     where user_id = '11111111-1111-1111-1111-111111111111' and type = 'new_follower'),
  1,
  'bob, alice''i takip edince alice''e new_follower bildirimi düşüyor'
);

select is(
  (select actor_id from notifications
     where user_id = '11111111-1111-1111-1111-111111111111' and type = 'new_follower'),
  '22222222-2222-2222-2222-222222222222'::uuid,
  'bildirimin actor_id''si bob'
);

-- Alice kendi bildirimini görebiliyor, bob göremiyor.
set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select is(
  (select count(*)::int from notifications where type = 'new_follower'),
  1,
  'alice kendi bildirimini görebiliyor'
);

set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
select is(
  (select count(*)::int from notifications where type = 'new_follower'),
  0,
  'bob, alice''e giden bildirimi göremiyor (select_own RLS)'
);

-- ============================================================
-- Yeni yorum bildirimi — kendine yorum yapınca bildirim GİTMEMELİ.
-- ============================================================

-- Bob, alice'in rotasına yorum yapar -> alice'e bildirim gitmeli.
insert into route_comments (route_id, author_id, body)
values ('aaaaaaaa-0000-0000-0000-000000000001',
        '22222222-2222-2222-2222-222222222222', 'Güzel rota!');

set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select is(
  (select count(*)::int from notifications
     where user_id = '11111111-1111-1111-1111-111111111111' and type = 'new_comment'),
  1,
  'bob, alice''in rotasına yorum yapınca alice''e new_comment bildirimi düşüyor'
);

-- Alice kendi rotasına kendisi yorum yapar -> KENDİNE bildirim gitmemeli.
insert into route_comments (route_id, author_id, body)
values ('aaaaaaaa-0000-0000-0000-000000000001',
        '11111111-1111-1111-1111-111111111111', 'Kendi rotam hakkında not.');

select is(
  (select count(*)::int from notifications
     where user_id = '11111111-1111-1111-1111-111111111111' and type = 'new_comment'),
  1,
  'alice kendi rotasına yorum yapınca kendine bildirim GİTMİYOR (hala 1)'
);

-- ============================================================
-- notifications — istemci doğrudan satır ekleyemez.
-- ============================================================

select throws_ok(
  $$ insert into notifications (user_id, type)
     values ('11111111-1111-1111-1111-111111111111', 'new_follower') $$,
  'permission denied for table notifications',
  'istemci notifications''a doğrudan INSERT atamıyor (grant yok)'
);

-- ============================================================
-- notifications — sadece read_at güncellenebilir, başka sütun değil.
-- ============================================================

select lives_ok(
  $$ update notifications set read_at = now()
     where user_id = '11111111-1111-1111-1111-111111111111' and type = 'new_follower' $$,
  'alice kendi bildirimini okundu işaretleyebiliyor'
);

select is(
  (select read_at is not null from notifications
     where user_id = '11111111-1111-1111-1111-111111111111' and type = 'new_follower'),
  true,
  'read_at güncellendi'
);

select throws_ok(
  $$ update notifications set sent_at = now()
     where user_id = '11111111-1111-1111-1111-111111111111' and type = 'new_follower' $$,
  'permission denied for table notifications',
  'istemci sent_at''ı güncelleyemiyor (column-level grant yok)'
);

set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
select is(
  (select count(*)::int from notifications
     where user_id = '11111111-1111-1111-1111-111111111111' and read_at is not null),
  0,
  'bob, alice''in bildirimini okundu işaretleyemiyor (başkasının satırı hiç görünmüyor)'
);

select * from finish();
rollback;
