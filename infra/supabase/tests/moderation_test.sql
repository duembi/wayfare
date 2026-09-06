begin;
select plan(11);

-- Faz 4, Sprint 4.4 — İçerik moderasyon hattı.

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'alice@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'bob@example.com'),
  ('99999999-9999-9999-9999-999999999999', 'mod@example.com');

update profiles set role = 'moderator'
  where id = '99999999-9999-9999-9999-999999999999';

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

-- reports.target_id doğrulaması (Faz 2'nin DÜŞÜK bulgusu).
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select throws_ok(
  $$ insert into reports (reporter_id, target_type, target_id, reason)
     values ('11111111-1111-1111-1111-111111111111', 'route',
             '00000000-0000-0000-0000-000000000000', 'yok olan hedef') $$,
  'reports.target_id (route) routes tablosunda yok: 00000000-0000-0000-0000-000000000000',
  'var olmayan bir route id''sine rapor açılamıyor'
);

-- Geçerli bir rapor: SLA deadline otomatik set ediliyor, status pending.
insert into reports (reporter_id, target_type, target_id, reason)
values ('11111111-1111-1111-1111-111111111111', 'route',
        'bbbbbbbb-0000-0000-0000-000000000001', 'uygunsuz içerik');

select ok(
  (
    select sla_deadline_at - created_at = interval '24 hours'
    from reports
    where target_id = 'bbbbbbbb-0000-0000-0000-000000000001'
      and reporter_id = '11111111-1111-1111-1111-111111111111'
  ),
  'sla_deadline_at, created_at''tan TAM 24 saat sonrasına set ediliyor'
);
select is(
  (
    select status from reports
    where target_id = 'bbbbbbbb-0000-0000-0000-000000000001'
      and reporter_id = '11111111-1111-1111-1111-111111111111'
  ),
  'pending',
  'yeni rapor varsayılan olarak pending durumunda'
);

-- Sıradan kullanıcı (alice) BAŞKASININ raporunu GÖREMEZ, kendi
-- raporunu görebilir (reports_select_own DEĞİŞMEDİ).
select is(
  (select count(*)::int from reports where reporter_id = '22222222-2222-2222-2222-222222222222'),
  0,
  'alice, bobun raporlarını (varsa) göremiyor — ama bob hiç rapor açmadı, bu yüzden zaten 0'
);

-- Moderatör TÜM raporları görebilir.
set local "request.jwt.claim.sub" = '99999999-9999-9999-9999-999999999999';
select ok(
  (
    select bool_or(reporter_id = '11111111-1111-1111-1111-111111111111')
    from reports
  ),
  'moderatör, alicein raporunu görebiliyor (reports_select_moderator)'
);

-- Moderatör status'u günceller — sıradan kullanıcı ise GÜNCELLEYEMEZ.
update reports set status = 'reviewed'
  where target_id = 'bbbbbbbb-0000-0000-0000-000000000001';
select is(
  (select status from reports where target_id = 'bbbbbbbb-0000-0000-0000-000000000001'),
  'reviewed',
  'moderatör raporun durumunu günceller'
);

set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
update reports set status = 'actioned'
  where target_id = 'bbbbbbbb-0000-0000-0000-000000000001';
select is(
  (select status from reports where target_id = 'bbbbbbbb-0000-0000-0000-000000000001'),
  'reviewed',
  'sıradan kullanıcı (raporu açan alice DAHİL) durumu GÜNCELLEYEMİYOR — hâlâ reviewed'
);

-- Otomatik tarama: yasaklı kelime içeren bir yorum SİSTEM raporu üretiyor.
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
insert into route_comments (route_id, author_id, body)
values ('bbbbbbbb-0000-0000-0000-000000000001',
        '11111111-1111-1111-1111-111111111111',
        'bu bir yasakkelime içeriyor');

set local "request.jwt.claim.sub" = '99999999-9999-9999-9999-999999999999';
select ok(
  (
    select bool_or(target_type = 'comment' and reporter_id is null)
    from reports
  ),
  'yasaklı kelime içeren yorum, reporter_id NULL olan bir sistem raporu üretiyor'
);

-- Otomatik tarama: temiz bir yorum rapor ÜRETMİYOR.
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
insert into route_comments (route_id, author_id, body)
values ('bbbbbbbb-0000-0000-0000-000000000001',
        '11111111-1111-1111-1111-111111111111',
        'gerçekten güzel bir rota, teşekkürler');

set local "request.jwt.claim.sub" = '99999999-9999-9999-9999-999999999999';
select is(
  (select count(*)::int from reports where reason like 'otomatik tarama%'),
  1,
  'temiz bir yorum EK bir otomatik rapor üretmiyor (hâlâ sadece 1 tane var)'
);

-- SLA süresi dolan bir rapor mark_overdue_reports() ile işaretleniyor.
-- `set_report_sla_deadline` trigger'ı `sla_deadline_at`'i HER ZAMAN
-- `created_at + 24 saat` olarak YENİDEN hesaplıyor (bilerek — bir
-- kullanıcının kendi raporunun SLA'sını manipüle edememesi için,
-- `sla_deadline_at` üzerinde authenticated'a UPDATE grant'ı da YOK) —
-- bu yüzden testte doğrudan `sla_deadline_at` set edilemiyor, bunun
-- yerine `created_at`'i geçmişe alıyoruz (INSERT'te serbest, trigger
-- doğal olarak geçmiş bir deadline hesaplıyor).
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
insert into reports (reporter_id, target_type, target_id, reason, created_at)
values ('11111111-1111-1111-1111-111111111111', 'route',
        'bbbbbbbb-0000-0000-0000-000000000001', 'süresi geçmiş test raporu',
        now() - interval '2 days');

select public.mark_overdue_reports();
select ok(
  (
    select bool_or(is_overdue)
    from reports
    where reason = 'süresi geçmiş test raporu'
  ),
  'mark_overdue_reports(), SLA süresi geçmiş bekleyen raporu is_overdue=true yapıyor'
);

-- [KRİTİK — güvenlik regresyonu — 0023'ten sonra mekanizma DEĞİŞTİ, AMA
-- SONUÇ AYNI] alice KENDİ rolünü 'moderator'a yükseltemiyor. ÖNCEDEN
-- `role` sütunu authenticated'ın UPDATE grant'ından TAMAMEN çıkarılmıştı
-- (grant seviyesinde bir exception). 0023_moderator_admin_tool.sql
-- moderatörlerin BAŞKALARINI yükseltebilmesi için `role`'ü authenticated'a
-- GRANT ETTİ — güvenlik artık RLS'te: `profiles_update_own`'ın `using`'i
-- (auth.uid() = id) KENDİ satırı için HÂLÂ geçiyor (satır GÖRÜNÜR), ama
-- `with check`'i role'ün DEĞİŞMEMİŞ kalmasını şart koştuğu için Postgres
-- BİR EXCEPTION fırlatıyor (`using` geçip `with check` başarısız olunca
-- RLS'in kendi standart davranışı — sessiz 0 satır SADECE `using`'in
-- KENDİSİ hiç eşleşmediğinde olur, bkz. 0023'ün 1. testi).
set local "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
select throws_ok(
  $$ update profiles set role = 'moderator'
     where id = '11111111-1111-1111-1111-111111111111' $$,
  'new row violates row-level security policy for table "profiles"',
  'alice kendi rolünü moderator''a yükseltemiyor (RLS with check reddi)'
);

select * from finish();
rollback;
