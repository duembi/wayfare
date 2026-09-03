begin;
select plan(6);

-- Faz 5, Sprint 5.2 — POI kümeleme + küme içi seçim. Bkz.
-- infra/supabase/migrations/0017_poi_clustering.sql.
--
-- Test bölgesi BİLEREK Sprint 5.1'in gerçek pilot bbox'ından (Ankara/
-- Çankaya, lat 39.905-39.940) UZAK tutuldu (lat ~39.80) — yerel dev DB'de
-- zaten 349 gerçek POI var (poi-ingest'in canlı testinden), bu testin
-- sentetik verisiyle KARIŞMASIN.

set local role service_role;

-- Sıkı bir küme: 8 'natural' + 2 'cafe' + 1 'museum' + 1 'historic' =
-- 12 POI, hepsi birbirine ~20-40m mesafede (eps=300m'nin çok altında,
-- min_points=3'ün üstünde bir küme oluşturmaya yetiyor). tag_richness
-- (tags'teki anahtar sayısı) her POI için FARKLI, round-robin sırasının
-- deterministik olduğunu doğrulamak için.
insert into public.pois (source, osm_type, osm_id, category, name, location, tags)
select
  'osm', 'node', 9000000 + i,
  case
    when i <= 8 then 'natural'
    when i <= 10 then 'cafe'
    when i = 11 then 'museum'
    else 'historic'
  end,
  'Test POI ' || i,
  format('SRID=4326;POINT(%s %s)', 32.80 + (i * 0.00003), 39.80 + (i * 0.00003))::geography,
  (select jsonb_object_agg('k' || g, 'v') from generate_series(1, i) as g)
from generate_series(1, 12) as i;

-- İzole bir POI: kümeye ~2km uzakta, tek başına — min_points=3'ü
-- karşılayamadığı için ST_ClusterDBSCAN bunu GÜRÜLTÜ (NULL) sayar.
insert into public.pois (source, osm_type, osm_id, category, name, location, tags)
values (
  'osm', 'node', 9099999, 'cafe', 'İzole Kafe',
  'SRID=4326;POINT(32.83 39.82)', '{"amenity": "cafe"}'
);

select is(
  (
    select count(distinct cluster_id)::int
    from select_poi_clusters(39.79, 32.79, 39.83, 32.84)
  ),
  1,
  'sıkı 12 POI TEK bir kümeye ayrılıyor, izole POI hiçbir kümede değil'
);

select is(
  (select count(*)::int from select_poi_clusters(39.79, 32.79, 39.83, 32.84)),
  9,
  'p_max_per_cluster=9 (varsayılan) aşılmıyor — 12 üyeli kümeden en fazla 9 seçiliyor'
);

select is(
  (
    select count(distinct category)::int
    from select_poi_clusters(39.79, 32.79, 39.83, 32.84)
  ),
  4,
  'round-robin seçim TÜM 4 kategoriyi temsil ediyor, tek kategoriye yığılmıyor'
);

select is(
  (
    select count(*)::int
    from select_poi_clusters(39.79, 32.79, 39.83, 32.84)
    where category = 'natural'
  ),
  5,
  '8 üyeli natural kategorisi bile round-robin ile 5''e sınırlanıyor (2 cafe + 1 museum + 1 historic + 5 natural = 9)'
);

select is(
  (
    select count(*)::int
    from select_poi_clusters(39.79, 32.79, 39.83, 32.84)
    where name = 'İzole Kafe'
  ),
  0,
  'izole (gürültü) POI seçime hiç girmiyor'
);

-- p_min_points büyütülünce (13) 12 üyeli küme artık YETERSİZ kalır —
-- hiçbir küme oluşmaz, boş sonuç döner.
select is(
  (
    select count(*)::int
    from select_poi_clusters(39.79, 32.79, 39.83, 32.84, p_min_points := 13)
  ),
  0,
  'min_points küme büyüklüğünü aşınca hiçbir küme oluşmuyor'
);

select * from finish();
rollback;
