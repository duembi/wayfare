begin;
select plan(10);

-- Test kullanıcıları.
insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com');

-- Alice: iki YAYINLANMIŞ rota (farklı mod/kategori, aynı bölgede, filtre
-- testleri için) + bir TASLAK (asla görünmemeli testi için).
set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';

insert into public.routes (id, creator_id, title, mode, categories, geom, status)
values
  (
    'aaaaaaaa-0000-0000-0000-000000000001',
    '11111111-1111-1111-1111-111111111111',
    'Alice yürüyüş - doğa',
    'walk',
    '{nature}',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'published'
  ),
  (
    'aaaaaaaa-0000-0000-0000-000000000002',
    '11111111-1111-1111-1111-111111111111',
    'Alice bisiklet - kültür',
    'bike',
    '{culture}',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'published'
  ),
  (
    'aaaaaaaa-0000-0000-0000-000000000003',
    '11111111-1111-1111-1111-111111111111',
    'Alice taslak',
    'walk',
    '{nature}',
    'SRID=4326;LINESTRING Z(29.0 41.0 0, 29.001 41.01 0)',
    'draft'
  );

-- Bob: aynı mod/kategoride ama ÇOK UZAK (İstanbul -> Ankara, ~350km) bir
-- rota — yarıçap filtresini test etmek için.
set local "request.jwt.claim.sub" = '22222222-2222-2222-2222-222222222222';

insert into public.routes (id, creator_id, title, mode, categories, geom, status)
values (
  'bbbbbbbb-0000-0000-0000-000000000001',
  '22222222-2222-2222-2222-222222222222',
  'Bob yürüyüş - Ankara',
  'walk',
  '{nature}',
  'SRID=4326;LINESTRING Z(32.8597 39.9334 0, 32.8607 39.9344 0)',
  'published'
);

-- [KRİTİK — regresyon testi] alice kendi taslağını sorgulasa BİLE
-- discover_routes onu döndürmemeli — RLS'in "kendi taslağını görebilir"
-- kuralına güvenmek burada YANLIŞ (bkz. 0004_discover_routes.sql'deki
-- kendi yorumu, 0003'teki geom-budama bypass'ıyla aynı sınıf hata).
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select is(
  (
    select count(*)::int from discover_routes(29.0, 41.0, p_radius_m := 500000)
    where id = 'aaaaaaaa-0000-0000-0000-000000000003'
  ),
  0,
  'taslak, sahibi sorgulasa bile discover_routes sonucunda hiç görünmüyor'
);

-- Mod filtresi: 'walk' alice'in yürüyüş rotasını döner, bisiklet rotasını değil.
select ok(
  (
    select bool_or(id = 'aaaaaaaa-0000-0000-0000-000000000001')
    from discover_routes(29.0, 41.0, p_mode := 'walk', p_radius_m := 500000)
  ),
  'mod=walk filtresi alice''in yürüyüş rotasını döndürüyor'
);
select is(
  (
    select count(*)::int
    from discover_routes(29.0, 41.0, p_mode := 'walk', p_radius_m := 500000)
    where id = 'aaaaaaaa-0000-0000-0000-000000000002'
  ),
  0,
  'mod=walk filtresi alice''in bisiklet rotasını DIŞARIDA bırakıyor'
);

-- Kategori filtresi (dizi kesişimi): 'culture' bisiklet rotasını döner,
-- doğa rotasını değil.
select ok(
  (
    select bool_or(id = 'aaaaaaaa-0000-0000-0000-000000000002')
    from discover_routes(
      29.0, 41.0,
      p_categories := array['culture']::route_category[],
      p_radius_m := 500000
    )
  ),
  'kategori=culture filtresi alice''in bisiklet rotasını döndürüyor'
);
select is(
  (
    select count(*)::int
    from discover_routes(
      29.0, 41.0,
      p_categories := array['culture']::route_category[],
      p_radius_m := 500000
    )
    where id = 'aaaaaaaa-0000-0000-0000-000000000001'
  ),
  0,
  'kategori=culture filtresi alice''in doğa rotasını DIŞARIDA bırakıyor'
);

-- Yarıçap: ST_DWithin ile dar bir yarıçap Bob'un Ankara'daki rotasını
-- hariç tutmalı, geniş bir yarıçap dahil etmeli.
select is(
  (
    select count(*)::int
    from discover_routes(29.0, 41.0, p_radius_m := 5000)
    where id = 'bbbbbbbb-0000-0000-0000-000000000001'
  ),
  0,
  'dar yarıçap (5km) Bob''un ~350km uzaktaki rotasını hariç tutuyor'
);
select ok(
  (
    select bool_or(id = 'bbbbbbbb-0000-0000-0000-000000000001')
    from discover_routes(29.0, 41.0, p_radius_m := 500000)
  ),
  'geniş yarıçap (500km) Bob''un rotasını dahil ediyor'
);

-- Grant doğrulaması: anon rolü de (giriş yapmadan keşif) fonksiyonu
-- çağırabilmeli, sadece yayınlanmış 3 rotayı (alice x2 + bob x1) görmeli.
reset role;
set local role anon;
select is(
  (select count(*)::int from discover_routes(29.0, 41.0, p_radius_m := 500000)),
  3,
  'anon rolü discover_routes''u çağırabiliyor, sadece 3 yayınlanmış rotayı görüyor'
);

-- Keyset (cursor tabanlı) sayfalama — backlog: "discover_routes basit
-- LIMIT/OFFSET sayfalama kullanıyor", bkz. 0007_discover_routes_keyset.sql
-- (ham hotness üzerinden) ve 0011_discover_personalization.sql (artık
-- final_score üzerinden — kişiselleştirme skoru eklenince cursor'ın
-- taşıdığı alan da değişti). 3 yayınlanmış rota var (alice x2 + bob x1,
-- hepsi AYNI konumda/hotness'ta olduğundan final_score'ları da eşit —
-- sıralama created_at/id tie-break'ine düşüyor, TAM DA imlecin üçüncü
-- alanının gerekçesi). Sayfa 1 (limit=2) + imleçle istenen sayfa 2,
-- tekrarsız ve eksiksiz TAM 3 satırı kapsamalı.
set local role authenticated;
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';

select is(
  (
    select count(*)::int
    from discover_routes(29.0, 41.0, p_radius_m := 500000, p_limit := 2)
  ),
  2,
  'ilk sayfa (limit=2) tam olarak 2 satır döner'
);

select is(
  (
    with page1 as (
      select
        id, final_score, created_at,
        row_number() over () as rn
      from discover_routes(29.0, 41.0, p_radius_m := 500000, p_limit := 2)
    ),
    cursor_row as (
      select final_score, created_at, id from page1 where rn = 2
    ),
    page2 as (
      select id
      from discover_routes(
        29.0, 41.0, p_radius_m := 500000, p_limit := 10,
        p_cursor_score := (select final_score from cursor_row),
        p_cursor_created_at := (select created_at from cursor_row),
        p_cursor_id := (select id from cursor_row)
      )
    )
    select count(distinct id)::int from (
      select id from page1
      union all
      select id from page2
    ) combined
  ),
  3,
  'sayfa 1 + imleçle istenen sayfa 2, TAM 3 benzersiz rotayı (tekrarsız) kapsıyor'
);

select * from finish();
rollback;
