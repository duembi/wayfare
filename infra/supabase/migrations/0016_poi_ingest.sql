-- Faz 5, Sprint 5.1 — Overpass POI çıkarma hattı. Bkz.
-- docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2c > Sprint 5.1,
-- docs/01_MIMARI_VE_TEKNOLOJI.md §7.6.
--
-- `pois`, AI rota üretim hattının (Faz 5) ham girdisi — OSM'den Overpass
-- API ile çekilen turizm/tarih/kafe/doğa noktaları. Mobil uygulama bu
-- tabloyu HİÇ okumaz/yazmaz; sadece infra/supabase/functions/poi-ingest
-- (service_role) yazar, sonraki sprintler (5.2 kümeleme, 5.3 TSP+Valhalla)
-- okur. Yine de public select açık bırakıldı — POI konumları zaten OSM'de
-- herkese açık, gizlenecek bir şey yok, ve ileride bir keşif özelliği
-- doğrudan okumak isteyebilir (bkz. discover_routes'un routes'u okuma
-- deseni) — kapalı bir tablo tutmanın somut bir kazancı yok.
create table pois (
  id uuid primary key default gen_random_uuid(),
  source text not null default 'osm',
  -- OSM kimlikleri SADECE kendi eleman tipi içinde benzersiz (bir node ve
  -- bir way aynı sayısal id'yi taşıyabilir) — bu yüzden benzersizlik
  -- (source, osm_type, osm_id) ÜÇLÜSÜNE ait, osm_id TEK BAŞINA değil.
  osm_type text not null check (osm_type in ('node', 'way', 'relation')),
  osm_id bigint not null,
  -- §7.6'nın kategori listesi (tourism=museum, historic=*, amenity=cafe,
  -- natural=*) — hangi OSM etiketinin eşleştiğini taşır, serbest metin
  -- DEĞİL; poi-ingest fonksiyonu bunu sorgunun kendi filtre koluna göre
  -- belirler (bkz. index.ts).
  category text not null check (category in ('museum', 'historic', 'cafe', 'natural')),
  name text,
  location geography(point, 4326) not null,
  -- Overpass elemanının ham `tags` nesnesi — kümeleme/seçim aşamalarının
  -- (Sprint 5.2) ihtiyaç duyabileceği ek sinyaller (ör. wikidata, opening_hours)
  -- şimdiden şemaya sütun olarak EKLENMEDİ, ihtiyaç görülmeden genişletilmeyecek.
  tags jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (source, osm_type, osm_id)
);

create index pois_location_idx on pois using gist (location);
create index pois_category_idx on pois (category);

alter table pois enable row level security;
alter table pois force row level security;

create policy "pois_select_all"
  on pois
  for select
  using (true);

grant select on pois to authenticated, anon;

-- Yazma SADECE service_role — poi-ingest Edge Function'ı bununla çağrılır,
-- istemci hiçbir zaman POI yazmaz/silmez.
grant select, insert, update, delete on pois to service_role;
