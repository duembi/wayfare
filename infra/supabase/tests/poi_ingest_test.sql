begin;
select plan(6);

-- Faz 5, Sprint 5.1 — Overpass POI çıkarma hattı. Bkz.
-- infra/supabase/migrations/0016_poi_ingest.sql,
-- infra/supabase/functions/poi-ingest/index.ts.

-- service_role gerçek Overpass verisiyle iki eleman ekliyor.
set local role service_role;
insert into public.pois (source, osm_type, osm_id, category, name, location, tags)
values
  (
    'osm', 'node', 123456789, 'museum', 'Test Müzesi',
    'SRID=4326;POINT(32.82 39.92)', '{"tourism": "museum", "name": "Test Müzesi"}'
  ),
  (
    'osm', 'way', 987654321, 'cafe', 'Test Kafe',
    'SRID=4326;POINT(32.83 39.93)', '{"amenity": "cafe", "name": "Test Kafe"}'
  );

select is(
  (select count(*)::int from public.pois),
  2,
  'service_role iki POI ekleyebiliyor'
);

-- unique(source, osm_type, osm_id) — aynı elemanın ikinci kez upsert'i
-- (ör. poi-ingest'in aynı bölgeyi tekrar taraması) yinelenen satır ÜRETMEZ,
-- var olanı GÜNCELLER (ON CONFLICT DO UPDATE, index.ts'in upsert'i).
insert into public.pois (source, osm_type, osm_id, category, name, location, tags)
values (
  'osm', 'node', 123456789, 'museum', 'Test Müzesi (güncellendi)',
  'SRID=4326;POINT(32.82 39.92)', '{"tourism": "museum", "name": "Test Müzesi (güncellendi)"}'
)
on conflict (source, osm_type, osm_id) do update set name = excluded.name;

select is(
  (select count(*)::int from public.pois),
  2,
  'aynı (source, osm_type, osm_id) ikinci kez yazılınca satır sayısı ARTMIYOR'
);

select is(
  (select name from public.pois where osm_id = 123456789),
  'Test Müzesi (güncellendi)',
  'çakışan satır GÜNCELLENDİ, yeni satır eklenmedi'
);

-- Bir node ve bir way AYNI sayısal id'yi taşıyabilir — osm_id TEK BAŞINA
-- benzersizlik için yeterli DEĞİL, osm_type'ın da anahtara dahil olduğu
-- burada doğrulanıyor.
insert into public.pois (source, osm_type, osm_id, category, name, location, tags)
values (
  'osm', 'way', 123456789, 'historic', 'Aynı id, farklı tip',
  'SRID=4326;POINT(32.80 39.90)', '{"historic": "monument"}'
);

select is(
  (select count(*)::int from public.pois where osm_id = 123456789),
  2,
  'aynı osm_id, FARKLI osm_type ile ayrı satır olarak eklenebiliyor'
);

-- Herkes okuyabilir (POI konumları zaten OSM'de herkese açık).
set local role authenticated;
select is(
  (select count(*)::int from public.pois),
  3,
  'authenticated rolü tüm POI''leri okuyabiliyor'
);

-- Ama SADECE service_role yazabilir — istemci hiçbir zaman POI yazmaz.
select throws_ok(
  $$ insert into public.pois (source, osm_type, osm_id, category, location)
     values ('osm', 'node', 1, 'cafe', 'SRID=4326;POINT(0 0)') $$,
  'permission denied for table pois',
  'authenticated rolü POI yazamıyor'
);

select * from finish();
rollback;
