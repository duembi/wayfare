-- Sprint 2.2 — sosyal sinyal: yıldızlama, yorumlar, rapor/engelleme
-- iskeleti, ve gerçek hotness formülü.
--
-- Tam moderasyon hattı (otomatik tarama + rapor kuyruğu + 24s SLA) BİLEREK
-- burada değil — docs/01_MIMARI_VE_TEKNOLOJI.md bunu açıkça Faz 4'e
-- koyuyor. Bu sprint sadece KULLANICI TARAFI eylemlerini (raporla/engelle)
-- ekliyor; raporların bir moderatör tarafından incelenmesi ayrı bir sprint.

-- ============================================================
-- 1. Yıldızlama
-- ============================================================

create table route_stars (
  id uuid primary key default gen_random_uuid(),
  route_id uuid not null references routes (id) on delete cascade,
  user_id uuid not null references profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (route_id, user_id)
);

create index route_stars_route_idx on route_stars (route_id);

alter table route_stars enable row level security;
alter table route_stars force row level security;

-- Sadece KENDİ yıldızladıklarını görebilir — toplam sayı zaten
-- routes.star_count'ta herkese açık, tek tek "kim yıldızladı" satırları
-- gizlilik varsayılanı gereği kişiye özel (CLAUDE.md'nin genel gizlilik
-- tutumuyla tutarlı — bkz. geom budama, şifreli lokal DB).
create policy "route_stars_select_own"
  on route_stars
  for select
  using (user_id = (select auth.uid()));

-- [docs/01_MIMARI_VE_TEKNOLOJI.md §6.4] "Bu rotaya yıldız ver" → auth.uid()
-- JWT'den al, gövdeden değil. Ayrıca: (1) sadece YAYINLANMIŞ rotalar
-- yıldızlanabilir, (2) kullanıcı KENDİ rotasını yıldızlayamaz — aksi halde
-- kendi popülerlik sinyalini şişirebilir (0003_routes.sql'deki hotness
-- manipülasyonu bulgusuyla aynı sınıf risk, bu kez UPDATE değil INSERT
-- üzerinden).
create policy "route_stars_insert_own"
  on route_stars
  for insert
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from routes r
      where r.id = route_id
        and r.status = 'published'
        and r.creator_id <> (select auth.uid())
    )
  );

create policy "route_stars_delete_own"
  on route_stars
  for delete
  using (user_id = (select auth.uid()));

grant select, insert, delete on route_stars to authenticated;

-- star_count denormalize sayacı SADECE bu trigger ile değişir — client'ın
-- routes.star_count'u doğrudan UPDATE etme izni zaten yok (0003'teki
-- sütun-seviyeli GRANT). security definer ZORUNLU: authenticated rolünün
-- routes.star_count üzerinde UPDATE ayrıcalığı yok (bilerek, aynı sebep),
-- bu trigger fonksiyonu tablo sahibinin (migration'ı uygulayan rol)
-- ayrıcalığıyla çalışıp bunu güvenli, kontrollü bir şekilde aşıyor.
create or replace function public.bump_route_star_count()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    update routes set star_count = star_count + 1 where id = new.route_id;
    return new;
  elsif tg_op = 'DELETE' then
    update routes set star_count = star_count - 1 where id = old.route_id;
    return old;
  end if;
  return null;
end;
$$;

create trigger route_stars_bump_count
  after insert or delete on route_stars
  for each row execute function public.bump_route_star_count();

-- ============================================================
-- 2. Engelleme — route_comments'in SELECT politikası buna referans
--    verdiği için yorumlardan ÖNCE tanımlanmalı.
-- ============================================================

create table user_blocks (
  id uuid primary key default gen_random_uuid(),
  blocker_id uuid not null references profiles (id) on delete cascade,
  blocked_id uuid not null references profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create index user_blocks_blocker_idx on user_blocks (blocker_id);

alter table user_blocks enable row level security;
alter table user_blocks force row level security;

create policy "user_blocks_select_own"
  on user_blocks
  for select
  using (blocker_id = (select auth.uid()));

create policy "user_blocks_insert_own"
  on user_blocks
  for insert
  with check (blocker_id = (select auth.uid()));

create policy "user_blocks_delete_own"
  on user_blocks
  for delete
  using (blocker_id = (select auth.uid()));

grant select, insert, delete on user_blocks to authenticated;
-- anon'a da SELECT gerekli — discover_routes SECURITY INVOKER olduğu için
-- çağıran rolün (anon dahil) user_blocks'ta SELECT ayrıcalığı olmalı, RLS
-- zaten anon'u (auth.uid() = null) hiçbir satırla eşleştirmeyecek ama GRANT
-- olmadan sorgu "permission denied" ile RLS'e hiç ulaşamadan patlıyor
-- (gerçek `supabase test db` çalıştırılınca yakalandı — bkz. Ç8'in aynı
-- gerekçeli notu, 0003_routes.sql).
grant select on user_blocks to anon;

-- ============================================================
-- 3. Yorumlar
-- ============================================================

create table route_comments (
  id uuid primary key default gen_random_uuid(),
  route_id uuid not null references routes (id) on delete cascade,
  author_id uuid not null references profiles (id) on delete cascade,
  body text not null check (length(body) between 1 and 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index route_comments_route_idx on route_comments (route_id, created_at);

alter table route_comments enable row level security;
alter table route_comments force row level security;

-- Yorumlar rota gibi kamuya açık içerik — yayınlanmış bir rotanın
-- yorumlarını HERKES (anon dahil) görebilir, tıpkı rotanın kendisi gibi.
-- TEK istisna: beni engellemiş değil, BENİM engellediğim kullanıcıların
-- yorumları bana gösterilmez (auth.uid() null ise — yani anon — bu kontrol
-- her zaman true'ya düşer, engelleme sadece giriş yapmış kullanıcılar
-- arasında anlamlı).
create policy "route_comments_select_visible"
  on route_comments
  for select
  using (
    exists (select 1 from routes r where r.id = route_id and r.status = 'published')
    and not exists (
      select 1 from user_blocks b
      where b.blocker_id = (select auth.uid()) and b.blocked_id = author_id
    )
  );

create policy "route_comments_insert_own"
  on route_comments
  for insert
  with check (
    author_id = (select auth.uid())
    and exists (select 1 from routes r where r.id = route_id and r.status = 'published')
  );

create policy "route_comments_update_own"
  on route_comments
  for update
  using (author_id = (select auth.uid()))
  with check (author_id = (select auth.uid()));

create policy "route_comments_delete_own"
  on route_comments
  for delete
  using (author_id = (select auth.uid()));

grant select, insert, delete on route_comments to authenticated;
-- Sütun-seviyeli: yorumu düzenlerken sadece `body` değişebilir —
-- route_id/author_id/created_at'i UPDATE'e açmak 0003_routes.sql'deki
-- aynı hatayı (id/creator_id dışında her şeyi GRANT'e açık bırakmak)
-- tekrarlardı. `updated_at` kendi trigger'ıyla (aşağıda) yönetiliyor,
-- GRANT'e hiç eklenmedi.
grant update (body) on route_comments to authenticated;
grant select on route_comments to anon;

create trigger route_comments_set_updated_at
  before update on route_comments
  for each row execute function public.set_updated_at();

-- comment_count — bkz. bump_route_star_count'un aynı gerekçeli notu.
create or replace function public.bump_route_comment_count()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    update routes set comment_count = comment_count + 1 where id = new.route_id;
    return new;
  elsif tg_op = 'DELETE' then
    update routes set comment_count = comment_count - 1 where id = old.route_id;
    return old;
  end if;
  return null;
end;
$$;

create trigger route_comments_bump_count
  after insert or delete on route_comments
  for each row execute function public.bump_route_comment_count();

-- ============================================================
-- 4. Rapor (moderasyon İSKELETİ — bkz. dosya başı notu)
-- ============================================================

create table reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references profiles (id) on delete cascade,
  target_type text not null check (target_type in ('route', 'comment', 'user')),
  target_id uuid not null,
  reason text not null check (length(reason) between 1 and 500),
  created_at timestamptz not null default now()
);

alter table reports enable row level security;
alter table reports force row level security;

-- Defter (ledger) mantığıyla aynı: rapor bir AUDIT KAYDI, kimse (raportör
-- dahil) UPDATE/DELETE edemez — sadece INSERT + kendi raporlarını SELECT.
-- Bir moderatörün bunları incelemesi (status geçişi vb.) Faz 4'ün
-- moderasyon hattı kapsamında, henüz bir moderatör rolü/RLS'i yok.
create policy "reports_select_own"
  on reports
  for select
  using (reporter_id = (select auth.uid()));

create policy "reports_insert_own"
  on reports
  for insert
  with check (reporter_id = (select auth.uid()));

grant select, insert on reports to authenticated;

-- [KRİTİK] discover_routes'u, engellediğim kullanıcıların rotalarını
-- keşif listesinden gerçekten dışlayacak şekilde YENİDEN TANIMLIYORUZ —
-- 0004_discover_routes.sql'i DEĞİŞTİRMİYORUZ (şipilmiş migration'lar asla
-- elle düzenlenmez), `create or replace` ile üstüne yazıyoruz. İmza
-- (parametre listesi) BİREBİR aynı kalmalı, yoksa PostgREST'in şema
-- önbelleği eski/yeni iki farklı overload görüp belirsizlik hatası verir.
create or replace function public.discover_routes(
  p_lng double precision,
  p_lat double precision,
  p_mode travel_mode default null,
  p_categories route_category[] default null,
  p_radius_m double precision default 15000,
  p_limit int default 20,
  p_offset int default 0
)
returns table (
  id uuid,
  title text,
  categories route_category[],
  mode travel_mode,
  length_m double precision,
  est_duration_s integer,
  elevation_gain_m double precision,
  star_count integer,
  comment_count integer,
  completion_count integer,
  distance_m double precision,
  preview_geojson text,
  created_at timestamptz
)
language sql
stable
as $$
  select
    r.id,
    r.title,
    r.categories,
    r.mode,
    r.length_m,
    r.est_duration_s,
    r.elevation_gain_m,
    r.star_count,
    r.comment_count,
    r.completion_count,
    ST_Distance(r.start_point, o.origin) as distance_m,
    ST_AsGeoJSON(r.geom_preview) as preview_geojson,
    r.created_at
  from public.routes r,
       lateral (
         select ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography as origin
       ) o
  where
    r.status = 'published'
    and (p_mode is null or r.mode = p_mode)
    and (p_categories is null or r.categories && p_categories)
    and ST_DWithin(r.start_point, o.origin, p_radius_m)
    and not exists (
      select 1 from user_blocks b
      where b.blocker_id = (select auth.uid()) and b.blocked_id = r.creator_id
    )
  order by r.hotness desc, r.created_at desc
  limit p_limit
  offset p_offset;
$$;

grant execute on function public.discover_routes to authenticated, anon;

-- ============================================================
-- 5. Gerçek hotness formülü (Sprint 2.1'de iskelet bırakılmıştı)
-- ============================================================
--
-- docs/01_MIMARI_VE_TEKNOLOJI.md §2.2'nin tam formülü:
--   hotness = wilson_lower_bound(star_count, view_count) × time_decay(age_hours)
-- BİLEREK TAM UYGULANMADI — wilson_lower_bound'un ihtiyaç duyduğu
-- `view_count` (rota kaç kez görüntülendi) hiç TAKİP EDİLMİYOR; bunu
-- eklemek ayrı bir özellik (rota detay ekranı + görüntüleme sayacı,
-- henüz yok). Bunun yerine time_decay bileşenini DOĞRUDAN star_count'a
-- uyguluyoruz (Hacker News gravity formülü, aynı üstel: (yaş_saat + 2)^1.5)
-- — girdisi eksiksiz (star_count gerçek), sadece Wilson'ın istatistiksel
-- "az oyla şişirmeyi cezalandırma" inceliği yok. view_count eklenince bu
-- fonksiyon wilson_lower_bound'u da içerecek şekilde genişletilmeli
-- (bkz. docs/backlog.md).
create or replace function public.recompute_route_hotness()
returns void
language sql
security definer set search_path = public
as $$
  update routes
  set hotness = star_count / power(
    greatest(extract(epoch from (now() - created_at)) / 3600.0, 0) + 2,
    1.5
  )
  where status = 'published';
$$;

-- Saatte bir toplu güncelle — her yıldızda DEĞİL (docs'un kendi uyarısı:
-- "yazma amplifikasyonu yaratır").
select cron.schedule(
  'recompute-route-hotness',
  '0 * * * *',
  $$select public.recompute_route_hotness();$$
);
