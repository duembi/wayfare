-- Faz 5, Sprint 5.4'ün tamamlanışı — moderatörlerin AI taslaklarını
-- inceleyip yayınlayabilmesi/reddedebilmesi. Bkz.
-- apps/mobile/lib/features/ai_drafts/, docs/backlog.md'nin
-- "AI taslaklarını incelemek için bir moderatör ekranı YOK" maddesi.
--
-- [KEŞFEDİLEN BOŞLUK] `routes_select_published_or_own` (0003_routes.sql)
-- SADECE `creator_id = auth.uid()` ile taslak görünürlüğü veriyor — AI
-- taslaklarının sahibi `wayfare_ai` sistem hesabı (0018_ai_route_draft.sql),
-- gerçek bir kullanıcının auth.uid()'i HİÇ ONA eşit olamaz. Yani ŞU ANA
-- KADAR bir moderatör bile AI taslaklarını normal RLS ile GÖREMİYORDU —
-- tek yol service_role ile elle psql/Studio'ydu (backlog'un kendi notu).
-- Bu migration moderatörlere ÖZEL bir SELECT/UPDATE yolu açıyor.

-- [CANLI TEST SIRASINDA KEŞFEDİLEN GERÇEK HATA] `status = 'draft'` TEK
-- BAŞINA yeterli değil — PostgREST `UPDATE ... RETURNING` için satırı
-- GÜNCELLEDİKTEN SONRAKİ hâliyle bu AYNI SELECT politikasına karşı tekrar
-- kontrol ediyor. Moderatör bir taslağı REDDEDİNCE (`status='removed'`),
-- güncellenmiş satır artık `status='draft'` DEĞİL — hiçbir SELECT
-- politikasına uymuyor, PostgREST BOŞ bir sonuç döndürüyor,
-- `moderateAiDraft` bunu (satır sayısı 0 diye) YANLIŞLIKLA "yetkisiz
-- reddedildi" (`RouteNotFound`) sanıyordu — GERÇEK bir Dart adapter
-- testiyle yakalandı ("approve: false" senaryosu FAIL verdi). `status in
-- ('draft', 'removed')` moderatörün REDDETTİĞİ bir taslağı da görebilmesini
-- sağlıyor (makul: reddettiğin bir şeyi görebilmelisin) — `listAiDrafts`
-- zaten AYRICA `status='draft'` filtreliyor, reddedilenler kuyrukta
-- görünmeye devam ETMİYOR.
create policy "routes_select_ai_draft_moderator"
  on routes
  for select
  using (
    source = 'ai'
    and status in ('draft', 'removed')
    and exists (
      select 1 from profiles
      where id = (select auth.uid()) and role = 'moderator'
    )
  );

-- Moderatör SADECE bir AI taslağını publish/removed'a çevirebilir —
-- `with check` başka bir status'a veya AI-dışı bir kaynağa GEÇİŞİ
-- engelliyor (0014_moderation.sql'in "sütun-seviyeli/satır-seviyeli
-- daraltma" felsefesinin AYNISI). Sütun tarafı zaten
-- `grant update (..., status, ...)`'un (0003_routes.sql) İÇİNDE — moderatör
-- de `authenticated` rolünün bir üyesi, ayrı bir GRANT gerekmiyor.
create policy "routes_update_ai_draft_moderator"
  on routes
  for update
  using (
    source = 'ai'
    and status = 'draft'
    and exists (
      select 1 from profiles
      where id = (select auth.uid()) and role = 'moderator'
    )
  )
  with check (source = 'ai' and status in ('published', 'removed'));

-- Moderatörün taslağı incelerken hangi POI'lerden oluştuğunu görebilmesi
-- için (bkz. 0019_route_ai_pois.sql'in "draft kaldığı sürece KİMSEYE
-- görünmez" notu — moderatör BURADA istisna).
create policy "route_ai_pois_select_moderator"
  on route_ai_pois
  for select
  using (
    exists (
      select 1 from routes r
      where r.id = route_ai_pois.route_id and r.source = 'ai' and r.status = 'draft'
    )
    and exists (
      select 1 from profiles
      where id = (select auth.uid()) and role = 'moderator'
    )
  );
