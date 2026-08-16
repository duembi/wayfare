-- Her auth.users satırının bire bir karşılığı olan profil tablosu.
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null unique,
  display_name text,
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- CLAUDE.md kural 5: her yeni tabloda RLS, ENABLE + FORCE, en az bir SELECT
-- ve bir INSERT politikası.
alter table public.profiles enable row level security;
alter table public.profiles force row level security;

create policy "profiles_select_all"
  on public.profiles
  for select
  using (true);

create policy "profiles_insert_own"
  on public.profiles
  for insert
  with check (auth.uid() = id);

create policy "profiles_update_own"
  on public.profiles
  for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- RLS politikaları yalnızca ROL zaten tablo yetkisine sahipse devreye girer —
-- config.toml'daki auto_expose_new_tables=false (yeni varsayılan) yeni
-- tablolara otomatik GRANT vermiyor. GRANT olmadan authenticated/anon
-- "permission denied for table" ile RLS'e hiç ulaşamadan reddedilir.
grant select, insert, update on public.profiles to authenticated;
grant select on public.profiles to anon;

-- Yeni kullanıcı auth.users'a düşünce otomatik bir profiles satırı oluştur.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (id, username)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'username', new.id::text));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
