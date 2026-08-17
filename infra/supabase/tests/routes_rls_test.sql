begin;
select plan(8);

-- RLS gerçekten enable + force edilmiş mi? (CLAUDE.md kural 5)
select ok(
  (select relrowsecurity from pg_class where oid = 'public.routes'::regclass),
  'routes: row level security enabled'
);
select ok(
  (select relforcerowsecurity from pg_class where oid = 'public.routes'::regclass),
  'routes: row level security forced'
);

-- Test kullanıcıları.
insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com');

-- Alice olarak bağlan, ~1113m'lik bir taslak rota ekle (150m budama sonrası
-- hâlâ anlamlı uzunlukta kalsın diye — 1 derece enlem ≈ 111.32km sabit).
set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';

insert into public.routes (id, creator_id, title, mode, geom, status)
values (
  '33333333-3333-3333-3333-333333333333',
  '11111111-1111-1111-1111-111111111111',
  'Test rotası',
  'walk',
  'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
  'draft'
);

select ok(
  (select status from public.routes where id = '33333333-3333-3333-3333-333333333333') = 'draft',
  'taslak rota eklendi, status=draft'
);

-- Bob taslağı GÖREMEMELİ.
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
select is(
  (select count(*)::int from public.routes where id = '33333333-3333-3333-3333-333333333333'),
  0,
  'bob, alice''in taslağını göremiyor'
);

-- Alice yayınlıyor — budama tetiklenmeli (1113m -> ~813m, ~150m her uçtan).
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
update public.routes set status = 'published'
  where id = '33333333-3333-3333-3333-333333333333';

select ok(
  (select ST_Length(geom) from public.routes where id = '33333333-3333-3333-3333-333333333333') < 1000,
  'yayınlama sonrası geom budandı (1113m -> <1000m)'
);

-- [security-auditor bulgusu, KRİTİK — regresyon testi] Zaten yayınlanmış bir
-- rotaya HAM (budanmamış) geom'u tekrar PATCH etmeyi dene. Düzeltmeden önce
-- bu, budamayı ATLAYIP ham uç noktaları (ev adresi) sızdırırdı çünkü trigger
-- koşulu sadece draft->published GEÇİŞİNDE tetikleniyordu.
update public.routes set geom = 'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)'::geography
  where id = '33333333-3333-3333-3333-333333333333';

select ok(
  (select ST_Length(geom) from public.routes where id = '33333333-3333-3333-3333-333333333333') < 1000,
  'yayınlanmış rotaya ham geom PATCH edilince YİNE budanıyor (regresyon testi)'
);

-- [security-auditor bulgusu, YÜKSEK — regresyon testi] hotness gibi
-- hesaplanmış sayaçlar, rota SAHİBİ tarafından bile doğrudan UPDATE
-- edilemez (sütun-seviyeli GRANT dışında bırakıldı).
select throws_like(
  $$ update public.routes set hotness = 999 where id = '33333333-3333-3333-3333-333333333333' $$,
  '%permission denied%',
  'rota sahibi bile hotness''ı doğrudan güncelleyemiyor'
);

-- Bob, Alice'in rotasını güncelleyemez (cross-user reject, RLS).
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
update public.routes set title = 'ele geçirildi'
  where id = '33333333-3333-3333-3333-333333333333';

select is(
  (select title from public.routes where id = '33333333-3333-3333-3333-333333333333'),
  'Test rotası',
  'bob, alice''in rotasını güncelleyemiyor (0 satır etkilendi)'
);

select * from finish();
rollback;
