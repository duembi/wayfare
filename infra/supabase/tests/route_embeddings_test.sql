begin;
select plan(3);

-- Faz 5, Sprint 5.5 — pgvector içerik bazlı öneri. Bkz.
-- infra/supabase/migrations/0020_route_embeddings.sql.
--
-- Gerçek bir embedding modeli olmadan (bkz. ADR-0011 > Doğrulama) SENTETİK
-- vektörlerle test ediliyor — kontrollü bir benzerlik ilişkisi kurup
-- `similar_routes`'un GERÇEKTEN en yakını en önce döndürdüğü doğrulanıyor.

set local role service_role;

insert into public.routes (id, creator_id, title, mode, geom, status, description, embedding)
values
  (
    'cccccccc-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001',
    'Kaynak rota', 'walk', 'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.801 39.801 0)',
    'published', 'kaynak açıklama',
    (select array_agg(1.0)::vector(1024) from generate_series(1, 1024))
  ),
  (
    'cccccccc-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001',
    'Neredeyse aynı rota', 'walk', 'SRID=4326;LINESTRING Z(32.81 39.81 0, 32.811 39.811 0)',
    'published', 'çok benzer açıklama',
    -- kaynakla NEREDEYSE aynı yönde — sadece son 4 boyut farklı.
    (
      select array_agg(case when g > 1020 then 0.9 else 1.0 end)::vector(1024)
      from generate_series(1, 1024) as g
    )
  ),
  (
    'cccccccc-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000001',
    'Alakasız rota', 'walk', 'SRID=4326;LINESTRING Z(32.82 39.82 0, 32.821 39.821 0)',
    'published', 'tamamen farklı açıklama',
    -- kaynağın TAM TERSİ yönde — kosinüs mesafesi maksimuma yakın olmalı.
    (select array_agg(-1.0)::vector(1024) from generate_series(1, 1024))
  ),
  (
    'cccccccc-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000001',
    'Taslak (görünmemeli)', 'walk', 'SRID=4326;LINESTRING Z(32.80 39.80 0, 32.801 39.801 0)',
    'draft', 'taslak açıklama',
    (select array_agg(1.0)::vector(1024) from generate_series(1, 1024))
  );

select is(
  (select route_id from similar_routes('cccccccc-0000-0000-0000-000000000001') limit 1),
  'cccccccc-0000-0000-0000-000000000002'::uuid,
  'en benzer vektöre sahip rota İLK sırada dönüyor'
);

select is(
  (select count(*)::int from similar_routes('cccccccc-0000-0000-0000-000000000001')),
  2,
  '"Alakasız rota" da (daha uzak ama HÂLÂ published) sonuçta var, sadece SIRALAMADA en altta — toplamda 2 aday (taslak hariç)'
);

select is(
  (
    select count(*)::int from similar_routes('cccccccc-0000-0000-0000-000000000001')
    where route_id = 'cccccccc-0000-0000-0000-000000000004'
  ),
  0,
  'draft (taslak) bir rota öneri sonucuna HİÇ girmiyor'
);

select * from finish();
rollback;
