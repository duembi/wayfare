-- Faz 4, Sprint 4.5 — Push bildirimleri (ADR-0009'un uyguladığı mimari).
-- Bkz. docs/adr/0009-push-bildirim-mimarisi.md, docs/backlog.md.
--
-- Bu migration İKİ tabanı kurar: cihaz push token'ları (push_tokens) ve
-- uygulama-içi/push bildirim kayıtları (notifications). Webhook zinciri
-- (notifications INSERT -> Edge Function -> FCM) ADR-0009'un "Mimari"
-- bölümündeki tasarımı birebir izler: `supabase_functions.http_request`
-- trigger fonksiyonu canlı DB'de doğrulandı (bkz. bu sprint'in Claude Code
-- oturumu — `\sf supabase_functions.http_request` ile kaynağı okundu).
--
-- [ÖNEMLİ] O generic fonksiyon yerine BURADA özel bir wrapper yazıyoruz
-- (`public.notify_push_webhook`), çünkü generic fonksiyon URL/header'ları
-- TG_ARGV sabiti olarak alıyor — yani migration dosyasına (git'e) gömülü
-- olmaları gerekirdi. Edge Function URL'i ve servis hesabı sırrı ortama
-- göre değişir (local/prod) ve prod'daki değer bir SIR — CLAUDE.md kural 6
-- ("sır hiçbir zaman kaynak koda girmez") gereği migration'a YAZILAMAZ.
-- Çözüm: Supabase Vault (extension zaten kurulu, canlı doğrulandı:
-- supabase_vault 0.3.1). Wrapper, `vault.decrypted_secrets`'tan iki adı
-- okur: 'push_edge_function_url' ve 'push_edge_function_secret'. Bu
-- ikisi migration'da OLUŞTURULMAZ — her ortamda elle bir kere
-- `select vault.create_secret(...)` ile ayarlanır (bkz. bu dosyanın
-- sonundaki not). Ayarlanmamışsa (ör. bu migration'ı ilk çalıştıran taze
-- bir local ortam) wrapper sessizce hiçbir şey yapmaz — bildirim satırı
-- yine de oluşur, sadece push gönderilmez. Bu, projedeki "arka plan yan
-- etkisi birincil işlemi asla bloklamaz" felsefesiyle (ör. hotness/view
-- count trigger'ları) aynı desen.

-- ============================================================
-- 1. push_tokens — cihaz FCM/APNs token kaydı.
-- ============================================================

create table push_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles (id) on delete cascade,
  token text not null,
  platform text not null check (platform in ('android', 'ios')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- Bilerek `unique (token)` DEĞİL, `unique (user_id, token)`: aynı
  -- cihazda hesap değişimi (çıkış/giriş) durumunda aynı token birden
  -- fazla user_id'ye GEÇİCİ olarak bağlı kalabilir. Bunu önlemek istemci
  -- sorumluluğu — çıkışta kendi token'ını silmesi gerekir (bkz.
  -- push_tokens_delete_own). v1 kapsamında bu, iki kullanıcı arasında
  -- token paylaşımını (yanlış kişiye push) TAMAMEN önlemez ama pratikte
  -- (tek kullanıcı, tek cihaz) yeterli — genişletilmiş çok-hesaplı senaryo
  -- gelecekte "Yeniden değerlendirme tetikleyicisi"ne uygun bir konu.
  unique (user_id, token)
);

create index push_tokens_user_idx on push_tokens (user_id);

alter table push_tokens enable row level security;
alter table push_tokens force row level security;

create policy "push_tokens_select_own"
  on push_tokens
  for select
  using (user_id = (select auth.uid()));

create policy "push_tokens_insert_own"
  on push_tokens
  for insert
  with check (user_id = (select auth.uid()));

create policy "push_tokens_update_own"
  on push_tokens
  for update
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "push_tokens_delete_own"
  on push_tokens
  for delete
  using (user_id = (select auth.uid()));

grant select, insert, update, delete on push_tokens to authenticated;

-- Edge Function servis rolüyle çağrılacak (bkz. aşağıdaki notification
-- gönderim akışı) — push atarken hedef kullanıcının TÜM token'larını
-- okuyabilmesi lazım. [KRİTİK — 0014_moderation.sql'deki service_role
-- grant-boşluğu deneyimiyle AYNI ders]: BYPASSRLS, tablo düzeyi GRANT'ı
-- değiştirmez, service_role'e açıkça select verilmeli.
grant select on push_tokens to service_role;

-- ============================================================
-- 2. notifications — uygulama-içi + push bildirim kayıtları.
-- ============================================================

create table notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles (id) on delete cascade,
  type text not null check (type in ('new_follower', 'new_comment')),
  actor_id uuid references profiles (id) on delete set null,
  route_id uuid references routes (id) on delete cascade,
  comment_id uuid references route_comments (id) on delete cascade,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  -- Push gönderim denemesi ne zaman yapıldı — gözlemlenebilirlik için
  -- (ADR-0009 "Doğrulama" bölümü). Sadece Edge Function (service_role ile)
  -- yazar, istemci asla.
  sent_at timestamptz
);

create index notifications_user_idx on notifications (user_id, created_at desc);

alter table notifications enable row level security;
alter table notifications force row level security;

create policy "notifications_select_own"
  on notifications
  for select
  using (user_id = (select auth.uid()));

-- Sadece "okundu" işaretleme — istemci ASLA satır oluşturamaz (bkz.
-- aşağıdaki trigger'lar, SECURITY DEFINER ile RLS'i bypass ederek satır
-- ekler). `read_at` DIŞINDA hiçbir sütuna client erişimi yok — 0014'teki
-- profiles.role sızıntısıyla AYNI sınıf hatayı burada baştan önlüyoruz:
-- geniş bir `grant update on notifications` ileride yeni bir sütun
-- eklendiğinde (ör. gelecekte bir "type" değişimi) sessizce
-- genişleyebilirdi.
create policy "notifications_update_own_read_at"
  on notifications
  for update
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

grant select on notifications to authenticated;
grant update (read_at) on notifications to authenticated;

-- Edge Function, push gönderdikten sonra sent_at'i işaretler; webhook
-- payload'ı zaten tam satırı içerdiğinden (bkz. supabase_functions.
-- http_request kaynağı: `record` alanı) ayrıca SELECT'e ihtiyacı yok, ama
-- push_tokens join'i için actor/route bilgisi gerekebilir diye select de
-- veriyoruz.
grant select, update (sent_at) on notifications to service_role;

-- ============================================================
-- 3. Bildirim üretim tetikleyicileri.
-- ============================================================

-- Yeni takipçi. `follows` tablosunun kendisi zaten kendini-takip (CHECK) ve
-- engelleneni-takip (RLS + is_blocked_by) durumlarını engellediğinden,
-- burada ekstra bir kontrole gerek yok — satır varsa bildirim geçerli.
create or replace function public.notify_new_follower()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into notifications (user_id, type, actor_id)
  values (new.followed_id, 'new_follower', new.follower_id);
  return new;
end;
$$;

create trigger follows_notify
  after insert on follows
  for each row execute function public.notify_new_follower();

-- Yeni yorum. route_comments_insert_own (0006_block_enforcement.sql) zaten
-- "rota sahibi beni engellememiş" kontrolünü yapıyor, ama KENDİ rotana
-- yorum yapmayı engellemiyor (bu meşru bir davranış) — bu yüzden burada
-- "kendine bildirim gitmesin" kontrolü AYRICA gerekli.
create or replace function public.notify_new_comment()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_creator_id uuid;
begin
  select creator_id into v_creator_id from routes where id = new.route_id;

  if v_creator_id is not null and v_creator_id <> new.author_id then
    insert into notifications (user_id, type, actor_id, route_id, comment_id)
    values (v_creator_id, 'new_comment', new.author_id, new.route_id, new.id);
  end if;

  return new;
end;
$$;

create trigger route_comments_notify
  after insert on route_comments
  for each row execute function public.notify_new_comment();

-- ============================================================
-- 4. Push webhook — notifications INSERT -> Edge Function -> FCM.
-- ============================================================

create or replace function public.notify_push_webhook()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_url text;
  v_secret text;
begin
  select decrypted_secret into v_url
    from vault.decrypted_secrets where name = 'push_edge_function_url';
  select decrypted_secret into v_secret
    from vault.decrypted_secrets where name = 'push_edge_function_secret';

  -- Vault sırları ayarlanmamışsa (taze local ortam) sessizce çık — bu
  -- ikincil yan etkinin birincil işlemi (bildirim satırının oluşması)
  -- bloklaması KABUL EDİLEMEZ, hotness/view_count trigger'larındaki
  -- "best-effort, asla ana yolu kesme" ilkesiyle aynı.
  if v_url is null or v_secret is null then
    return new;
  end if;

  perform net.http_post(
    url := v_url,
    body := to_jsonb(new),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer ' || v_secret
    ),
    timeout_milliseconds := 5000
  );

  return new;
end;
$$;

create trigger notifications_push_webhook
  after insert on notifications
  for each row execute function public.notify_push_webhook();

-- ============================================================
-- Ortam kurulumu (migration DIŞINDA, elle yapılır — sır git'e girmez):
--
--   -- LOCAL: pg_net, DB konteynerinin İÇİNDEN çalışır — `127.0.0.1` DEĞİL,
--   -- Docker network'ündeki Kong servisinin adı kullanılmalı (canlı
--   -- doğrulandı, bkz. infra/supabase/functions/push/index.ts doc'u):
--   --   select vault.create_secret(
--   --     'http://kong:8000/functions/v1/push', 'push_edge_function_url'
--   --   );
--   -- PROD:
--   select vault.create_secret(
--     '<edge function URL, ör. https://xxxx.supabase.co/functions/v1/push>',
--     'push_edge_function_url'
--   );
--   select vault.create_secret(
--     '<paylaşılan sır — Edge Function bunu Authorization header''ından
--       doğrular, FCM service account'tan BAĞIMSIZ>',
--     'push_edge_function_secret'
--   );
-- ============================================================
