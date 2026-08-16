begin;
select plan(4);

-- RLS gerçekten enable + force edilmiş mi? (CLAUDE.md kural 5)
select ok(
  (select relrowsecurity from pg_class where oid = 'public.profiles'::regclass),
  'profiles: row level security enabled'
);
select ok(
  (select relforcerowsecurity from pg_class where oid = 'public.profiles'::regclass),
  'profiles: row level security forced'
);

-- Test kullanıcıları — auth.users'a insert, on_auth_user_created trigger'ının
-- otomatik profil satırı oluşturduğunu doğrula.
insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com');

select is(
  (
    select count(*)::int from public.profiles
    where id in (
      '11111111-1111-1111-1111-111111111111',
      '22222222-2222-2222-2222-222222222222'
    )
  ),
  2,
  'on_auth_user_created trigger: iki kullanıcı için de otomatik profil oluştu'
);

-- Alice olarak authenticated rolüyle bağlan (auth.uid() bu session
-- değişkeninden okunuyor). Başkasının id'siyle profil eklemeye çalışmak
-- profiles_insert_own politikası tarafından reddedilmeli.
set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';

select throws_ok(
  $$ insert into public.profiles (id, username) values ('22222222-2222-2222-2222-222222222222', 'sahte') $$,
  'new row violates row-level security policy for table "profiles"',
  'başkasının id''siyle profil eklemek RLS tarafından reddediliyor'
);

select * from finish();
rollback;
