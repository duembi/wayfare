begin;
select plan(9);

-- Faz 4, Sprint 4.1 — Takip/takipçi.

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com'),
  ('33333333-3333-3333-3333-333333333333', 'carol@example.com');

set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';

-- Kendini takip edememe — CHECK constraint.
select throws_ok(
  $$ insert into follows (follower_id, followed_id)
     values ('11111111-1111-1111-1111-111111111111',
             '11111111-1111-1111-1111-111111111111') $$,
  'new row for relation "follows" violates check constraint "follows_check"',
  'alice kendisini takip edemiyor'
);

-- Alice, Bob'u takip eder.
insert into follows (follower_id, followed_id)
values ('11111111-1111-1111-1111-111111111111',
        '22222222-2222-2222-2222-222222222222');

select is(
  (select follower_count from profiles where id = '22222222-2222-2222-2222-222222222222'),
  1,
  'Bob''un follower_count''u alice takip edince 1 oluyor'
);
select is(
  (select following_count from profiles where id = '11111111-1111-1111-1111-111111111111'),
  1,
  'Alice''in following_count''u 1 oluyor'
);

-- Çift takip kaydı — unique constraint.
select throws_ok(
  $$ insert into follows (follower_id, followed_id)
     values ('11111111-1111-1111-1111-111111111111',
             '22222222-2222-2222-2222-222222222222') $$,
  'duplicate key value violates unique constraint "follows_follower_id_followed_id_key"',
  'aynı ikili için ikinci takip isteği unique constraint''e çarpıyor'
);

-- Başka birinin adına takip isteği atamama — RLS.
select throws_ok(
  $$ insert into follows (follower_id, followed_id)
     values ('22222222-2222-2222-2222-222222222222',
             '33333333-3333-3333-3333-333333333333') $$,
  'new row violates row-level security policy for table "follows"',
  'alice, bob''un follower_id''si ile bir satır ekleyemiyor'
);

-- Takipten çıkma — sayaçlar geri düşüyor.
delete from follows
  where follower_id = '11111111-1111-1111-1111-111111111111'
    and followed_id = '22222222-2222-2222-2222-222222222222';

select is(
  (select follower_count from profiles where id = '22222222-2222-2222-2222-222222222222'),
  0,
  'takipten çıkınca follower_count geri düşüyor'
);
select is(
  (select following_count from profiles where id = '11111111-1111-1111-1111-111111111111'),
  0,
  'takipten çıkınca following_count geri düşüyor'
);

-- Engellenen birini takip edememe (0006_block_enforcement.sql'in
-- is_blocked_by() fonksiyonuyla AYNI mekanizma).
set local "request.jwt.claim.sub" = '33333333-3333-3333-3333-333333333333';
insert into user_blocks (blocker_id, blocked_id)
values ('33333333-3333-3333-3333-333333333333',
        '11111111-1111-1111-1111-111111111111');

set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select throws_ok(
  $$ insert into follows (follower_id, followed_id)
     values ('11111111-1111-1111-1111-111111111111',
             '33333333-3333-3333-3333-333333333333') $$,
  'new row violates row-level security policy for table "follows"',
  'carol tarafından engellenen alice, carol''ı takip edemiyor'
);

-- Grant doğrulaması: anon rolü de takip listesini/sayaçlarını görebilmeli
-- (herkese açık sosyal sinyal, bkz. follows_select_all doc'u).
reset role;
set local role anon;
select lives_ok(
  $$ select count(*) from follows $$,
  'anon rolü follows tablosunu sorgulayabiliyor'
);

select * from finish();
rollback;
