-- Faz 5, Sprint 5.2 — POI kümeleme + küme içi seçim. Bkz.
-- docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2c > Sprint 5.2,
-- docs/01_MIMARI_VE_TEKNOLOJI.md §7.6 madde 2-3.
--
-- Kümeleme `ST_ClusterDBSCAN` ile yapılıyor — zaten kurulu PostGIS'in bir
-- parçası (infra/supabase/migrations/0001_extensions.sql), YENİ bir
-- extension/runtime GEREKMEDİ. H3 hex-indeksleme (§7.6'nın önerdiği
-- ikinci bir yöntem) BİLEREK EKLENMEDİ — h3-pg Supabase'in yönetilen
-- extension listesinde YOK, ve ST_ClusterDBSCAN tek başına yürünebilir
-- mesafede kümeleme için yeterli (gerçek bir performans sorunu
-- görülmeden H3 katmanı eklenmeyecek, YAGNI).
--
-- [BİLİNEN SINIRLAMA] `ST_Transform(..., 32636)` (UTM 36N — Ankara'nın
-- doğal bölgesi) SABİT KODLANDI. Pilot bölge tek şehir (Ankara/Çankaya)
-- olduğu sürece bu doğru; ikinci bir pilot şehir eklendiğinde (Faz 5'in
-- ötesinde bir genişleme) bu fonksiyon bbox'a göre uygun UTM dilimini
-- SEÇMELİ hale getirilmeli — şimdiden genelleştirmek (parametrik SRID)
-- tek şehirle test edilemeyen, ihtiyaçsız bir soyutlama olurdu.
create or replace function select_poi_clusters(
  p_south double precision,
  p_west double precision,
  p_north double precision,
  p_east double precision,
  p_eps_m double precision default 300,
  p_min_points integer default 3,
  p_max_per_cluster integer default 9
)
returns table (
  cluster_id integer,
  poi_id uuid,
  category text,
  name text,
  lat double precision,
  lon double precision
)
language sql
stable
as $$
  with clustered as (
    select
      id,
      category,
      name,
      ST_Y(location::geometry) as lat,
      ST_X(location::geometry) as lon,
      -- Popülerlik proxy'si: OSM etiket zenginliği (§7.6 madde 3'ün
      -- "popülerlik" kriteri) — gerçek bir ziyaretçi sayısı/puanlama OSM'de
      -- yok, tag sayısı (name, wikidata, opening_hours vb. ne kadar
      -- doluysa o kadar "iyi belgelenmiş"/olgun bir POI) makul bir vekil.
      (select count(*) from jsonb_object_keys(tags)) as tag_richness,
      ST_ClusterDBSCAN(
        ST_Transform(location::geometry, 32636),
        eps := p_eps_m,
        minpoints := p_min_points
      ) over () as cluster_id
    from pois
    where location && ST_MakeEnvelope(p_west, p_south, p_east, p_north, 4326)::geography
  ),
  -- Küme+kategori içinde zenginliğe göre sıra — round-robin seçimin
  -- (aşağıdaki `picked`) her kategoriden ÖNCE en iyisini almasını sağlar.
  ranked as (
    select
      *,
      row_number() over (
        partition by cluster_id, category order by tag_richness desc, id
      ) as category_rank
    from clustered
    -- ST_ClusterDBSCAN gürültü noktalarına (yürünebilir mesafede
    -- benzeri olmayan, izole POI'ler) NULL atar — bunlar bir rota
    -- kümesi OLAMAZ, baştan elenir.
    where cluster_id is not null
  ),
  -- Round-robin: önce her kategoriden 1. sıradaki, sonra her kategoriden
  -- 2. sıradaki... — §7.6 madde 3'ün "çeşitlilik" kriteri, TEK bir
  -- kategorinin (ör. çok sayıda 'natural' noktası) seçimi domine etmesini
  -- engeller.
  picked as (
    select
      *,
      row_number() over (
        partition by cluster_id order by category_rank asc, category asc
      ) as pick_order
    from ranked
  )
  select cluster_id, id as poi_id, category, name, lat, lon
  from picked
  where pick_order <= p_max_per_cluster
  order by cluster_id, pick_order;
$$;

-- Zaten public select edilebilen `pois` üzerinde çalışan bir security
-- invoker fonksiyon — pois_select_all RLS politikası zaten herkese açık,
-- ekstra bir bypass GEREKMİYOR.
grant execute on function select_poi_clusters(
  double precision, double precision, double precision, double precision,
  double precision, integer, integer
) to authenticated, anon, service_role;
