-- Faz 5, Sprint 5.4 — AI taslak rotanın hangi POI'lerden, hangi sırayla
-- oluştuğunun kaydı. Bkz. `infra/supabase/functions/ai-route-narrate/index.ts`.
--
-- [SPRINT 5.3'TE ATLANMIŞ BİR BAĞIMLILIK] `ai-route-draft` (0018) TSP
-- sıralı POI listesini SADECE bellekte kullanıp Valhalla geometrisine
-- çevirdikten sonra ATIYORDU — rota kaydedildikten sonra hangi POI'lerden
-- oluştuğu hiçbir yerde KALMIYORDU. Sprint 5.4'ün LLM'e "şu POI'lerden şu
-- POI'ye geçiş cümlesi yaz" diyebilmesi için bu bilgi GEREKLİ — bu
-- migration o eksikliği kapatıyor, `ai-route-draft`'ın index.ts'i de
-- artık rota oluşturduktan sonra bu tabloya yazıyor.
create table route_ai_pois (
  route_id uuid not null references routes (id) on delete cascade,
  poi_id uuid not null references pois (id) on delete cascade,
  visit_order integer not null,
  primary key (route_id, poi_id)
);

create index route_ai_pois_route_idx on route_ai_pois (route_id, visit_order);

alter table route_ai_pois enable row level security;
alter table route_ai_pois force row level security;

-- `route_media_select_visible`'ın (0013_route_media.sql) AYNI deseni —
-- rota kimin görebileceğiyse POI listesi de. [BİLİNEN SONUÇ] AI
-- taslaklarının sahibi `wayfare_ai` sistem hesabı (gerçek bir auth.uid()
-- HİÇ olamaz) — yani bir AI taslağı `draft` kaldığı sürece POI listesi
-- KİMSEYE (service_role hariç) görünmez, `published` olunca herkese açılır.
-- Bu BEKLENEN davranış, bir moderatör onay ekranı service_role/ayrı bir
-- yetki üzerinden bakar (Sprint 5.4'ün mobil/admin tarafı, bu migration'ın
-- kapsamı DIŞINDA).
create policy "route_ai_pois_select_visible"
  on route_ai_pois
  for select
  using (
    exists (
      select 1 from routes r
      where r.id = route_ai_pois.route_id
        and (r.status = 'published' or r.creator_id = (select auth.uid()))
    )
  );

grant select on route_ai_pois to authenticated, anon;
-- service_role'ün routes'ta yaşadığı AYNI grant boşluğuna burada baştan
-- düşmemek için (bkz. 0018_ai_route_draft.sql'in dosya sonu notu).
grant select, insert on route_ai_pois to service_role;

-- `ai-route-narrate`'in title/description UPDATE'i için — 0018'de sadece
-- select/insert verilmişti (o sprint UPDATE yapmıyordu), bu sprint YAPIYOR.
-- pgTAP'ta CANLI yakalandı: "permission denied for table routes" — AYNI
-- ders (BYPASSRLS tablo-düzeyi GRANT'ı DEĞİŞTİRMEZ) üçüncü kez tekrarlandı.
grant update on routes to service_role;
