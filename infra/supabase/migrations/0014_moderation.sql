-- Faz 4, Sprint 4.4 — İçerik moderasyon hattı. Bkz.
-- docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2b > Sprint 4.4.

-- ============================================================
-- 1. Moderatör rolü — Emre'nin kararıyla `profiles.role` sütunu
--    (ayrı bir `moderators` tablosu yerine — bu aşamada gereğinden
--    karmaşık olurdu, tek rol seviyesi yeterli).
-- ============================================================
alter table profiles
  add column role text not null default 'user'
    check (role in ('user', 'moderator'));

-- [KRİTİK — güvenlik] `0002_profiles.sql`'in `grant select, insert,
-- update on public.profiles to authenticated` satırı TÜM sütunları
-- kapsıyordu — `role` eklenince, `profiles_update_own` RLS'i (`auth.uid()
-- = id`) İLE BİRLEŞİNCE herhangi bir kullanıcı KENDİ rolünü
-- 'moderator'a yükseltebilirdi (bkz. 0003_routes.sql'deki hotness
-- manipülasyonu bulgusuyla AYNI sınıf risk). Tablo-geneli UPDATE
-- grant'ını GERİ ALIP sadece kullanıcının GERÇEKTEN değiştirmesi
-- gereken sütunlara (`display_name`, `avatar_url`) YENİDEN veriyoruz —
-- `role` artık SADECE `service_role` (RLS'i bypass eden) tarafından
-- değiştirilebilir, ör. gelecekteki bir admin aracıyla.
revoke update on public.profiles from authenticated;
grant update (display_name, avatar_url) on public.profiles to authenticated;

-- `service_role` bir kullanıcıyı moderatöre yükseltebilmeli (bkz.
-- gelecekteki bir admin aracı) — GERÇEKTEN test edilip (`\dp profiles`
-- ile) doğrulandı: `service_role`'ün BYPASS RLS özelliği sadece RLS
-- POLİTİKALARINI atlıyor, TABLO SEVİYESİ GRANT'ları ATLAMIYOR — bu
-- projede `service_role`'e daha önce hiçbir tabloda AÇIKÇA grant
-- verilmemişti (varsayılan olarak yoktu), `profiles` için ilk kez
-- burada gerekiyor.
grant select, update (role) on public.profiles to service_role;

-- ============================================================
-- 2. Faz 2'nin DÜŞÜK bulgusu: reports.target_id hiçbir tabloya karşı
--    doğrulanmıyordu. CHECK constraint bunu YAPAMAZ (cross-table
--    sorgu gerektiriyor) — BEFORE INSERT trigger'la.
-- ============================================================
create or replace function public.validate_report_target()
returns trigger
language plpgsql
as $$
begin
  if new.target_type = 'route' then
    if not exists (select 1 from routes where id = new.target_id) then
      raise exception 'reports.target_id (route) routes tablosunda yok: %', new.target_id;
    end if;
  elsif new.target_type = 'comment' then
    if not exists (select 1 from route_comments where id = new.target_id) then
      raise exception 'reports.target_id (comment) route_comments tablosunda yok: %', new.target_id;
    end if;
  elsif new.target_type = 'user' then
    if not exists (select 1 from profiles where id = new.target_id) then
      raise exception 'reports.target_id (user) profiles tablosunda yok: %', new.target_id;
    end if;
  end if;
  return new;
end;
$$;

create trigger reports_validate_target
  before insert on reports
  for each row execute function public.validate_report_target();

-- ============================================================
-- 3. reports'a durum + 24 saatlik SLA. Rapor bir AUDIT KAYDI olma
--    ilkesi (0005_social_signal.sql'in kendi yorumu) artık kısmen
--    gevşiyor: moderatörler `status`/`is_overdue`'yu güncelleyebilmeli,
--    ama reporter/target/reason HÂLÂ değiştirilemez (aşağıdaki UPDATE
--    politikası WITH CHECK ile bunu zorunlu kılıyor).
-- ============================================================
alter table reports
  add column status text not null default 'pending'
    check (status in ('pending', 'reviewed', 'actioned')),
  add column sla_deadline_at timestamptz,
  add column is_overdue boolean not null default false;

create or replace function public.set_report_sla_deadline()
returns trigger
language plpgsql
as $$
begin
  new.sla_deadline_at := new.created_at + interval '24 hours';
  return new;
end;
$$;

create trigger reports_set_sla_deadline
  before insert on reports
  for each row execute function public.set_report_sla_deadline();

-- Moderatörler TÜM raporları görebilmeli (reports_select_own zaten
-- SADECE kendi raporunu görmeye izin veriyordu — bu YENİ bir politika,
-- OR mantığıyla birlikte çalışır, mevcut politikayı DEĞİŞTİRMEZ).
create policy "reports_select_moderator"
  on reports
  for select
  using (
    exists (
      select 1 from profiles where id = (select auth.uid()) and role = 'moderator'
    )
  );

-- Moderatörler SADECE status/is_overdue güncelleyebilir — reporter_id/
-- target_type/target_id/reason/created_at/sla_deadline_at DEĞİŞTİRİLEMEZ
-- (bir moderatörün kendi raporunu "temizleyip" izini kaybettirmesi
-- riskine karşı, ledger ilkesinin ruhu korunuyor).
create policy "reports_update_moderator"
  on reports
  for update
  using (
    exists (
      select 1 from profiles where id = (select auth.uid()) and role = 'moderator'
    )
  )
  with check (
    exists (
      select 1 from profiles where id = (select auth.uid()) and role = 'moderator'
    )
  );

grant update (status, is_overdue) on reports to authenticated;

-- SLA süresi dolan bekleyen raporları işaretle — recompute_route_hotness'ın
-- (0005_social_signal.sql) AYNI "saatte bir toplu güncelle" deseni.
create or replace function public.mark_overdue_reports()
returns void
language sql
security definer set search_path = public
as $$
  update reports
  set is_overdue = true
  where status = 'pending' and sla_deadline_at < now() and not is_overdue;
$$;

select cron.schedule(
  'mark-overdue-reports',
  '0 * * * *',
  $$select public.mark_overdue_reports();$$
);

-- ============================================================
-- 4. Basit otomatik tarama — YAPAY ZEKA/ML bir sınıflandırıcı DEĞİL,
--    bilinçli olarak minimal bir kötü-kelime listesi (sprint'in kendi
--    kısıtı: "otomatik tarama minimal başlasın, gerçek ihtiyaç
--    görülmeden büyütülmesin"). Eşleşen bir yorum/rota başlığı için
--    SİSTEM raporu (reporter_id = null) otomatik oluşturulur —
--    `reports.reporter_id`'nin NOT NULL kısıtı bunun için gevşetildi.
-- ============================================================
alter table reports alter column reporter_id drop not null;

create or replace function public.contains_banned_word(p_text text)
returns boolean
language sql
immutable
as $$
  -- Test/örnek amaçlı bilinçli olarak SENTETİK bir liste — gerçek bir
  -- profanity sözlüğü ayrı, daha kapsamlı bir iş (bkz. docs/backlog.md).
  select p_text ~* '\y(yasakkelime|spamlink|dolandiricilik)\y';
$$;

create or replace function public.flag_banned_comment()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if public.contains_banned_word(new.body) then
    insert into reports (reporter_id, target_type, target_id, reason, status)
    values (null, 'comment', new.id, 'otomatik tarama: yasaklı kelime', 'pending');
  end if;
  return new;
end;
$$;

create trigger route_comments_flag_banned
  after insert on route_comments
  for each row execute function public.flag_banned_comment();

create or replace function public.flag_banned_route_title()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if public.contains_banned_word(new.title)
    and (tg_op = 'INSERT' or old.title is distinct from new.title)
  then
    insert into reports (reporter_id, target_type, target_id, reason, status)
    values (null, 'route', new.id, 'otomatik tarama: yasaklı kelime', 'pending');
  end if;
  return new;
end;
$$;

create trigger routes_flag_banned_title
  after insert or update on routes
  for each row execute function public.flag_banned_route_title();
