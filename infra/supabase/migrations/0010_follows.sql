-- Faz 4, Sprint 4.1 — Takip/takipçi (sosyal graf temeli). Bkz.
-- docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2b > Sprint 4.1.

create table follows (
  id uuid primary key default gen_random_uuid(),
  follower_id uuid not null references profiles (id) on delete cascade,
  followed_id uuid not null references profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  -- Çift takip kaydı fiziksel olarak imkansız — client'ın "zaten takip
  -- ediyor muyum" diye önce SELECT atıp sonra INSERT etmesi gerekmiyor,
  -- tek bir upsert-benzeri INSERT ... ON CONFLICT DO NOTHING yeterli.
  unique (follower_id, followed_id),
  -- Kendini takip edememe — route_stars'ın "kendi rotanı yıldızlayamazsın"
  -- kısıtıyla AYNI sınıf, burada bir RLS koşulu yerine daha ucuz bir CHECK
  -- constraint yeterli (auth.uid() karşılaştırması gerektirmiyor).
  check (follower_id <> followed_id)
);

create index follows_follower_idx on follows (follower_id);
create index follows_followed_idx on follows (followed_id);

alter table follows enable row level security;
alter table follows force row level security;

-- Takipçi/takip edilen LİSTELERİ (sadece toplam SAYI değil) herkese açık —
-- CLAUDE.md'nin route_stars'taki "kim yıldızladı gizli" tutumundan BİLEREK
-- FARKLI: takip ilişkisi bu ürün için (Instagram/Twitter benzeri) zaten
-- herkese açık bir sosyal sinyal, yıldızlama gibi "kişiye özel beğeni"
-- değil.
create policy "follows_select_all"
  on follows
  for select
  using (true);

-- [KRİTİK] `route_stars_insert_own`/`route_comments_insert_own`'un
-- (0006_block_enforcement.sql) AYNI deseni: bir kullanıcı KENDİSİNİ
-- engelleyen birini takip EDEMEMELİ — `is_blocked_by` zaten RLS'i bypass
-- eden bir SECURITY DEFINER fonksiyon olduğundan (bkz. o migration'ın
-- doc'u, "bob alice'in kendisini engellediğini RLS gereği GÖREMİYOR"
-- sorununu çözüyor), burada da doğrudan tekrar kullanılabiliyor.
create policy "follows_insert_own"
  on follows
  for insert
  with check (
    follower_id = (select auth.uid())
    and not public.is_blocked_by(followed_id)
  );

create policy "follows_delete_own"
  on follows
  for delete
  using (follower_id = (select auth.uid()));

grant select, insert, delete on follows to authenticated;
grant select on follows to anon;

-- Denormalize sayaçlar — routes.star_count/comment_count'un (bkz.
-- `bump_route_star_count`) AYNI gerekçeli deseni: ProfileScreen'in her
-- açılışında `count(*) from follows where ...` çalıştırmak yerine
-- `profiles`'a iki sütun eklenip TEK bir trigger ile bakımı yapılıyor.
alter table profiles add column follower_count integer not null default 0;
alter table profiles add column following_count integer not null default 0;

create or replace function public.bump_follow_counts()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    update profiles set following_count = following_count + 1
      where id = new.follower_id;
    update profiles set follower_count = follower_count + 1
      where id = new.followed_id;
    return new;
  elsif tg_op = 'DELETE' then
    update profiles set following_count = following_count - 1
      where id = old.follower_id;
    update profiles set follower_count = follower_count - 1
      where id = old.followed_id;
    return old;
  end if;
  return null;
end;
$$;

create trigger follows_bump_counts
  after insert or delete on follows
  for each row execute function public.bump_follow_counts();
