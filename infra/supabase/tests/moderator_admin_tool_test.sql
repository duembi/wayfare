begin;
select plan(6);

-- Faz 4, Sprint 4.4'ün açık kalan maddesi — "Moderatör atama/kaldırma
-- için bir admin aracı yok" — bkz. 0023_moderator_admin_tool.sql.

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com'),
  ('99999999-9999-9999-9999-999999999999', 'mod@example.com');

update profiles set role = 'moderator'
  where id = '99999999-9999-9999-9999-999999999999';

-- 1) Sıradan bir kullanıcı (Alice) BAŞKASININ (Bob) rolünü DEĞİŞTİREMEZ.
set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
update profiles set role = 'moderator'
  where id = '22222222-2222-2222-2222-222222222222';
select is(
  (select role from profiles where id = '22222222-2222-2222-2222-222222222222'),
  'user',
  'sıradan kullanıcı başkasını moderatöre YÜKSELTEMİYOR (RLS sessizce 0 satır)'
);

-- 2) Bir moderatör (mod) Bob'u GERÇEKTEN moderatöre yükseltebilir.
set local "request.jwt.claim.sub" = '99999999-9999-9999-9999-999999999999';
update profiles set role = 'moderator'
  where id = '22222222-2222-2222-2222-222222222222';
select is(
  (select role from profiles where id = '22222222-2222-2222-2222-222222222222'),
  'moderator',
  'moderatör başka bir kullanıcıyı GERÇEKTEN moderatöre yükseltebiliyor'
);

-- 3) AYNI moderatör Bob'u geri de alabilir.
update profiles set role = 'user'
  where id = '22222222-2222-2222-2222-222222222222';
select is(
  (select role from profiles where id = '22222222-2222-2222-2222-222222222222'),
  'user',
  'moderatör başka bir kullanıcıyı GERÇEKTEN geri alabiliyor'
);

-- 4) Bir moderatör KENDİ rolünü bu yoldan değiştiremez (kasıtlı kısıt —
--    "ilk moderatör" atamasının service_role gerektirmesiyle AYNI mantık,
--    bir moderatör yanlışlıkla kendini düşüremesin diye). `profiles_
--    update_own`'ın `using`'i KENDİ satırı için geçtiği (satır görünür)
--    ama `with check`'i role değişikliğini reddettiği için bu bir
--    EXCEPTION'a düşer (`moderation_test.sql`'in AYNI mekanizması).
select throws_ok(
  $$ update profiles set role = 'user'
     where id = '99999999-9999-9999-9999-999999999999' $$,
  'new row violates row-level security policy for table "profiles"',
  'moderatör KENDİ rolünü bu yoldan DEĞİŞTİREMİYOR (RLS with check reddi)'
);

-- 5) Sıradan bir kullanıcı (Bob, hâlâ 'user') KENDİ rolünü kendine
--    moderatör atayamaz — AYNI mekanizma, EXCEPTION.
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
select throws_ok(
  $$ update profiles set role = 'moderator'
     where id = '22222222-2222-2222-2222-222222222222' $$,
  'new row violates row-level security policy for table "profiles"',
  'sıradan kullanıcı KENDİ rolünü kendine moderatör atayamıyor (RLS with check reddi)'
);

-- 6) display_name/avatar_url sütunlarına yazma yetkisi (0014'ün ZATEN
--    verdiği) bu migration'la BOZULMADI — regresyon kontrolü.
update profiles set display_name = 'Bob B.'
  where id = '22222222-2222-2222-2222-222222222222';
select is(
  (select display_name from profiles where id = '22222222-2222-2222-2222-222222222222'),
  'Bob B.',
  'kullanıcı KENDİ display_name''ini hâlâ değiştirebiliyor (regresyon yok)'
);

select * from finish();
rollback;
