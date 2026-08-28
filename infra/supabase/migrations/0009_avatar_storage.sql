-- Backlog: "Avatar yükleme yok" (Faz 2, Sprint 2.3) — Faz 4'e ertelenmişti
-- ("Rota fotoğrafı/videosu + Supabase Storage" aynı altyapıyla birlikte
-- ele alınsın diye), ama Storage entegrasyonunun kendisi ufak ve izole
-- olduğundan (tek bucket, tek dosya türü) burada, rota medyası
-- beklenmeden ayrıca ele alınıyor.
--
-- Yol düzeni: `{user_id}/avatar.{ext}` — kullanıcı başına TEK dosya (yeni
-- bir yükleme `upsert: true` ile ÜZERİNE yazar, eskiyi silmeye gerek
-- kalmaz, storage'da eski dosya birikmez). RLS, `storage.foldername(name)`
-- ile yol'un İLK segmentinin `auth.uid()` olmasını zorunlu kılar — bir
-- kullanıcı BAŞKASININ klasörüne yazamaz/silemez, ama TÜM avatarlar
-- herkese açık okunur (profil fotoğrafları zaten herkese açık bir profil
-- alanı, gizlilik endişesi yok).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'avatars',
  'avatars',
  true,
  5242880, -- 5 MiB — bir profil fotoğrafı için fazlasıyla yeterli.
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

create policy "avatar_select_public"
  on storage.objects
  for select
  using (bucket_id = 'avatars');

create policy "avatar_insert_own"
  on storage.objects
  for insert
  with check (
    bucket_id = 'avatars'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

create policy "avatar_update_own"
  on storage.objects
  for update
  using (
    bucket_id = 'avatars'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

create policy "avatar_delete_own"
  on storage.objects
  for delete
  using (
    bucket_id = 'avatars'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );
