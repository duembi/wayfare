begin;
select plan(7);

-- Faz 5, Sprint 5.3 — AI taslak rota doğrulaması. Bkz.
-- infra/supabase/migrations/0018_ai_route_draft.sql.

select ok(
  exists(select 1 from public.profiles where username = 'wayfare_ai'),
  'AI sistem hesabı (wayfare_ai) migration''da gerçekten oluşturuldu'
);

select is(
  (select is_valid from validate_ai_route_geom(
    'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.801 39.801 0, 32.802 39.802 0)'
  )),
  true,
  'basit, kendini kesmeyen, mevcut rotayla örtüşmeyen bir geometri GEÇERLİ'
);

-- Bir "bowtie" — TEK bir noktada kendi üzerinden geçiyor ama HİÇBİR
-- kesiti tekrar YÜRÜMÜYOR (retrace_ratio=0) — bu GEÇERLİ kabul ediliyor.
-- Gerçek pilot veriyle (Anıtkabir kümesi, 9 duraklı gerçek bir AI rotası)
-- canlı test edilirken ST_IsSimple'ın bunun tam tersini yaptığı —
-- rotanın sadece %0.9'u kendini tekrar ederken TAMAMINI reddettiği —
-- keşfedildi (bkz. bu dosyanın migration'daki "PLANDAN SAPMA #2" notu).
select is(
  (select is_valid from validate_ai_route_geom(
    'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.81 39.81 0, 32.80 39.81 0, 32.81 39.80 0)'
  )),
  true,
  'TEK noktada kendine değen ama hiçbir kesiti tekrar etmeyen bir rota GEÇERLİ'
);

select is(
  (select reason from validate_ai_route_geom(
    -- aynı iki noktayı 5 kez ileri-geri yürüyen, gerçekten döngüye
    -- girmiş bir rota.
    'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.81 39.81 0, 32.80 39.80 0, 32.81 39.81 0, 32.80 39.80 0)'
  )),
  'excessive_retrace',
  'aynı kesiti tekrar tekrar yürüyen (retrace_ratio > 0.50) bir rota REDDEDİLİYOR'
);

set local role service_role;
insert into public.routes (id, creator_id, title, mode, geom, status)
values (
  'aaaaaaaa-0000-0000-0000-000000000098',
  '00000000-0000-0000-0000-000000000001',
  'Test — mevcut yayınlanmış rota',
  'walk',
  'SRID=4326;LINESTRING Z(32.700 39.700 0, 32.701 39.701 0, 32.702 39.702 0, 32.703 39.703 0)',
  'published'
);

-- `before_route_save` trigger'ı (0003_routes.sql) uçlardan gizlilik
-- budaması yaptığı için GERÇEKTEN saklanan geometri girdiden daha KISA —
-- adayı saklanmış (budanmış) aralığın TAM İÇİNE koyuyoruz ki örtüşme
-- gerçekten %100'e yakın çıksın (canlı test edilirken doğrulandı: girdiyle
-- birebir aynı bir aralık kullanmak budama YÜZÜNDEN sadece ~%40 örtüşme
-- veriyordu — bu TEST HATASI değil, budamanın GERÇEK bir sonucu).
select is(
  (select reason from validate_ai_route_geom(
    'SRID=4326;LINESTRING Z(32.7010 39.7010 0, 32.7015 39.7015 0, 32.7019 39.7019 0)'
  )),
  'overlaps_existing',
  'mevcut bir rotanın (budanmış hâliyle) neredeyse AYNISI olan bir aday REDDEDİLİYOR'
);

select is(
  (select is_valid from validate_ai_route_geom(
    'SRID=4326;LINESTRING Z(32.900 39.900 0, 32.901 39.901 0)'
  )),
  true,
  'mevcut rotalardan TAMAMEN uzak bir aday örtüşme yüzünden reddedilmiyor'
);

select is(
  (select is_valid from validate_ai_route_geom(
    'SRID=4326;LINESTRING Z(32.95 39.95 0, 32.95 39.95 0)'
  )),
  false,
  'sıfır uzunluklu (tek noktaya çöken) bir geometri REDDEDİLİYOR'
);

select * from finish();
rollback;
