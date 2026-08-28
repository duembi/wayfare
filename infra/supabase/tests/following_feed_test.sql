begin;
select plan(4);

-- Faz 4, Sprint 4.2 — Akış (get_following_feed).

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com'),
  ('33333333-3333-3333-3333-333333333333', 'carol@example.com');

set local role authenticated;
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';
insert into public.routes (id, creator_id, title, mode, geom, status)
values (
  'bbbbbbbb-0000-0000-0000-000000000001',
  '22222222-2222-2222-2222-222222222222',
  'Bob rotası',
  'walk',
  'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
  'published'
);

set local "request.jwt.claim.sub" = '33333333-3333-3333-3333-333333333333';
insert into public.routes (id, creator_id, title, mode, geom, status)
values
  (
    'cccccccc-0000-0000-0000-000000000001',
    '33333333-3333-3333-3333-333333333333',
    'Carol rotası (taslak — asla görünmemeli)',
    'walk',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'draft'
  );

-- Alice henüz kimseyi takip etmiyor — akış boş olmalı.
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select is(
  (select count(*)::int from get_following_feed(29.0, 41.0)),
  0,
  'kimseyi takip etmeyen alice''nin akışı BOŞ'
);

-- Alice, Bob'u takip eder — Bob'un rotası akışta görünmeli.
insert into follows (follower_id, followed_id)
values ('11111111-1111-1111-1111-111111111111',
        '22222222-2222-2222-2222-222222222222');

select ok(
  (
    select bool_or(id = 'bbbbbbbb-0000-0000-0000-000000000001')
    from get_following_feed(29.0, 41.0)
  ),
  'alice, bobu takip edince bobun rotası akışta görünüyor'
);

-- Alice, Carol'ı DA takip etse bile Carol'ın TASLAK rotası asla
-- görünmemeli — discover_routes'un AYNI regresyon testi (Faz 2'nin
-- "taslak, sahibi sorgulasa bile hiç görünmüyor" gerekçesi).
insert into follows (follower_id, followed_id)
values ('11111111-1111-1111-1111-111111111111',
        '33333333-3333-3333-3333-333333333333');

select is(
  (
    select count(*)::int from get_following_feed(29.0, 41.0)
    where id = 'cccccccc-0000-0000-0000-000000000001'
  ),
  0,
  'carolun taslağı, alice onu takip etse bile akışta HİÇ görünmüyor'
);

-- Alice, Bob'u engellerse (mevcut takip ilişkisi SİLİNMESE bile —
-- bkz. docs/backlog.md > Faz 4, Sprint 4.1 bilinen sınırlaması) Bob'un
-- rotası akıştan kaybolmalı.
insert into user_blocks (blocker_id, blocked_id)
values ('11111111-1111-1111-1111-111111111111',
        '22222222-2222-2222-2222-222222222222');

select is(
  (
    select count(*)::int from get_following_feed(29.0, 41.0)
    where id = 'bbbbbbbb-0000-0000-0000-000000000001'
  ),
  0,
  'alice bobu engelleyince, takip ilişkisi hâlâ dursa bile bobun '
  'rotası akıştan kayboluyor'
);

select * from finish();
rollback;
