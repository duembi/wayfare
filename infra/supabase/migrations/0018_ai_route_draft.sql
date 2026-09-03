-- Faz 5, Sprint 5.3 — TSP sıralama + Valhalla geometri + taslak rota. Bkz.
-- docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2c > Sprint 5.3,
-- infra/supabase/functions/ai-route-draft/index.ts.

-- ============================================================
-- 1. AI sistem hesabı — `routes.creator_id` NOT NULL + auth.users FK
--    zorunlu kılıyor (0002_profiles.sql). AI taslaklarının "sahipsiz"
--    olması şema değişikliği (creator_id nullable + onu okuyan her RLS
--    politikasını gözden geçirme) gerektirirdi — bunun yerine gerçek,
--    girişi hiç yapılamayacak bir sistem hesabı oluşturuluyor, tıpkı
--    `on_auth_user_created` trigger'ının (0002_profiles.sql) normal bir
--    kullanıcı için yaptığı gibi.
-- ============================================================
insert into auth.users (id, email, email_confirmed_at, raw_user_meta_data, created_at, updated_at)
values (
  '00000000-0000-0000-0000-000000000001',
  'ai-system@wayfare.internal',
  now(),
  '{"username": "wayfare_ai"}'::jsonb,
  now(),
  now()
);

update public.profiles
set display_name = 'Wayfare AI'
where id = '00000000-0000-0000-0000-000000000001';

-- [BİLİNEN SINIRLAMA — bilerek, kapsam dışı] Bu hesap sosyal özelliklerde
-- (kullanıcı arama, takip listeleri, profil sayfası) normal bir kullanıcı
-- gibi görünür — özel olarak FİLTRELENMİYOR. Gerçek bir kafa karışıklığı
-- görülmeden (ör. "neden AI'ı takip edebiliyorum") bir gizleme mekanizması
-- eklenmedi; docs/backlog.md'ye not düşüldü.

-- ============================================================
-- 2. AI taslak rota doğrulaması — §7.6 madde 7 ("Doğrulama"): uzunluk
--    makul mü, kendini kesiyor mu, mevcut rotalarla örtüşüyor mu.
--
-- [PLANDAN SAPMA #1 — bilerek] Sprint 5.3'ün planı (Bölüm 2c)
-- "ST_HausdorffDistance ile %70+ örtüşme" diyordu — uygulamaya geçilirken
-- bunun YANLIŞ olduğu ortaya çıktı: Hausdorff mesafesi iki eğri
-- arasındaki TEK bir en-kötü-durum sapmasıdır (metre cinsinden), temiz
-- bir "%N örtüşme" sayısı ÜRETMEZ. Bunun yerine STANDART bir teknik
-- kullanıldı: mevcut her rotayı 25m'lik bir koridora şişirip
-- (ST_Buffer), yeni rotanın bu koridorla kesişen kısmının UZUNLUK
-- oranını alıyoruz — gerçek bir yüzde, yorum gerektirmeyen bir eşik.
--
-- [PLANDAN SAPMA #2 — bilerek, GERÇEK pilot veriyle canlı test edilirken
-- keşfedildi] "Kendini kesiyor mu" kontrolü İLK ÖNCE `ST_IsSimple` ile
-- yazıldı — ama gerçek Anıtkabir kümesindeki 9 duraklı bir AI rotasında
-- (`ai-route-draft`'ın canlı çağrısı) bu, GAYET makul bir rotayı
-- reddetti: `ST_UnaryUnion(ST_Node(geom))` ile ölçülünce rotanın SADECE
-- %0.9'u (3694m'nin 34m'si) kendi üzerinden tekrar geçiyordu — yürünebilir
-- bir tur, TEK bir noktada kendine değince `ST_IsSimple` tüm rotayı
-- reddediyordu. Gerçek dünyada yakın POI'ler arası yürüyüş rotalarının
-- (özellikle Anıtkabir gibi TEK girişli bir kompleks içinde) BİR miktar
-- aynı yolu tekrar etmesi normaldir — bunu reddetmek özelliğin ANA
-- senaryosunu (birden fazla yakın POI'yi bağlamak) kırar. Bunun yerine
-- "retrace oranı" (rotanın ne kadarının ZATEN yürünmüş zemini tekrar
-- ettiği, `1 - benzersiz_uzunluk/toplam_uzunluk`) ölçülüyor — SADECE
-- rota gerçekten "döngüye girmiş" gibi aşırı bir tekrar içeriyorsa (>%50)
-- reddediliyor.
-- ============================================================
create or replace function validate_ai_route_geom(p_wkt text)
returns table (is_valid boolean, reason text, retrace_ratio double precision, max_overlap_ratio double precision)
language plpgsql
security definer set search_path = public
stable
as $$
declare
  v_geom geometry;
  v_geom_utm geometry;
  v_len double precision;
  v_unique_len double precision;
  v_retrace double precision;
  v_overlap double precision;
begin
  v_geom := ST_Force2D(ST_GeomFromEWKT(p_wkt));

  -- UTM 36N — Sprint 5.2'nin (0017_poi_clustering.sql) AYNI, BİLEREK
  -- Ankara-pilot-bölgesine özel sabit kodlama (bkz. o dosyanın doc'u).
  v_geom_utm := ST_Transform(ST_SetSRID(v_geom, 4326), 32636);
  v_len := ST_Length(v_geom_utm);

  if v_len <= 0 then
    return query select false, 'zero_length'::text, null::double precision, null::double precision;
    return;
  end if;

  -- `ST_Node` rotayı kendi üzerindeki her kesişim noktasında böler,
  -- `ST_UnaryUnion` çakışan/üst üste binen kesitleri TEK bir kopyaya
  -- indirger — sonuç, GERÇEKTEN kat edilen BENZERSİZ zemin. Aradaki fark
  -- ne kadar "tekrar yürünmüş" zemin olduğunu verir.
  v_unique_len := ST_Length(ST_UnaryUnion(ST_Node(v_geom_utm)));
  v_retrace := 1 - (v_unique_len / v_len);

  if v_retrace > 0.50 then
    return query select false, 'excessive_retrace'::text, v_retrace, null::double precision;
    return;
  end if;

  select max(
    ST_Length(
      ST_Intersection(
        ST_Buffer(ST_Force2D(ST_Transform(r.geom::geometry, 32636)), 25),
        v_geom_utm
      )
    ) / v_len
  )
  into v_overlap
  from routes r
  where r.status in ('draft', 'published');

  if v_overlap is not null and v_overlap > 0.70 then
    return query select false, 'overlaps_existing'::text, v_retrace, v_overlap;
    return;
  end if;

  return query select true, null::text, v_retrace, coalesce(v_overlap, 0);
end;
$$;

-- SECURITY DEFINER: TÜM mevcut rotalarla (RLS'in normalde gizlediği
-- başka kullanıcıların taslakları dahil) örtüşme kontrolü GEREKİYOR —
-- bu bir kullanıcıya görünürlük sağlamıyor, sadece iç bütünlük kontrolü.
-- Sadece ai-route-draft Edge Function'ı (service_role) çağırır.
grant execute on function validate_ai_route_geom(text) to service_role;

-- ============================================================
-- 3. `routes`'a service_role GRANT'ı — 0003_routes.sql SADECE
--    authenticated/anon'a grant veriyordu, service_role'ü UNUTMUŞTU
--    (0014_moderation.sql'in "BYPASSRLS tablo-düzeyi GRANT'ı DEĞİŞTİRMEZ"
--    dersinin AYNISI — pgTAP'ta canlı yakalandı: `permission denied for
--    table routes`, ai-route-draft'ın taslak INSERT'i service_role ile
--    yapılıyor).
-- ============================================================
grant select, insert on routes to service_role;
