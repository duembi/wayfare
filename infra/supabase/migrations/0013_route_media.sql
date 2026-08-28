-- Faz 4, Sprint 4.3 — Rota fotoğrafı/videosu. Bkz.
-- docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2b > Sprint 4.3.
--
-- `avatars` bucket'ının (`0009_avatar_storage.sql`) AYNI deseni, TEK
-- fark: avatar kullanıcı başına TEK sabit dosya adına (`avatar.{ext}`)
-- upsert ediyordu, burada bir rotanın BİRDEN FAZLA fotoğrafı olabileceği
-- için yol düzeni `{route_id}/{rastgele_dosya_adı}.{ext}` — RLS,
-- `storage.foldername(name)`'in İLK segmentinin, çağıranın SAHİBİ olduğu
-- bir rotanın id'si olmasını zorunlu kılıyor.

create table route_media (
  id uuid primary key default gen_random_uuid(),
  route_id uuid not null references routes (id) on delete cascade,
  storage_path text not null,
  media_type text not null default 'image' check (media_type in ('image')),
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create index route_media_route_idx on route_media (route_id);

alter table route_media enable row level security;
alter table route_media force row level security;

-- `routes_select_published_or_own` (0003_routes.sql) politikasının AYNI
-- görünürlük kuralı — bir rotanın medyası, rotanın KENDİSİ kimin
-- görebileceğiyse (yayınlanmış HERKESE, taslak SADECE sahibine) o
-- kişilere görünür.
create policy "route_media_select_visible"
  on route_media
  for select
  using (
    exists (
      select 1 from routes r
      where r.id = route_media.route_id
        and (r.status = 'published' or r.creator_id = (select auth.uid()))
    )
  );

create policy "route_media_insert_own"
  on route_media
  for insert
  with check (
    exists (
      select 1 from routes r
      where r.id = route_media.route_id
        and r.creator_id = (select auth.uid())
    )
  );

create policy "route_media_delete_own"
  on route_media
  for delete
  using (
    exists (
      select 1 from routes r
      where r.id = route_media.route_id
        and r.creator_id = (select auth.uid())
    )
  );

grant select, insert, delete on route_media to authenticated;
grant select on route_media to anon;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'route-media',
  'route-media',
  true,
  10485760, -- 10 MiB — avatar bucket'ından (5 MiB) daha büyük, rota
            -- fotoğrafları genelde daha yüksek çözünürlüklü.
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

create policy "route_media_storage_select_public"
  on storage.objects
  for select
  using (bucket_id = 'route-media');

create policy "route_media_storage_insert_own"
  on storage.objects
  for insert
  with check (
    bucket_id = 'route-media'
    and exists (
      select 1 from routes r
      where r.id::text = (storage.foldername(name))[1]
        and r.creator_id = (select auth.uid())
    )
  );

create policy "route_media_storage_delete_own"
  on storage.objects
  for delete
  using (
    bucket_id = 'route-media'
    and exists (
      select 1 from routes r
      where r.id::text = (storage.foldername(name))[1]
        and r.creator_id = (select auth.uid())
    )
  );
