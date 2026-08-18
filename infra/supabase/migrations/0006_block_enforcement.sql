-- Güvenlik denetimi bulgusu (ORTA, 2026-08-18) — bkz. bu sprint'in
-- Claude Code oturumu: `user_blocks` sadece OKUMA yönünde uygulanıyordu
-- (discover_routes ve route_comments_select_visible engellenen kullanıcıyı
-- gizliyor), YAZMA yönünde değil — Alice, Bob'u engellese bile hiçbir RLS
-- politikası Bob'un Alice'in rotasını yıldızlamasını/yorum yapmasını
-- durdurmuyordu. Kullanıcıya gösterilen metin ("bu kullanıcının rotaları
-- keşif listende görünmeyecek, yorumları gizlenecek") YANLIŞ bir vaatte
-- bulunmuyordu ama davranış, "engelledim" dendiğinde beklenen "karşı taraf
-- benimle artık etkileşime giremesin" garantisinden daha zayıftı.
--
-- [İLK DENEME BAŞARISIZ OLDU — gerçek pgTAP testiyle yakalandı] route_stars/
-- route_comments'in INSERT politikalarına doğrudan
-- `not exists (select 1 from user_blocks where blocker_id = r.creator_id
-- and blocked_id = auth.uid())` eklemek YETMİYOR: bu alt sorgu, ÇAĞIRANIN
-- (bob'un) RLS bağlamında çalışıyor, ve `user_blocks_select_own`
-- politikası (`using (blocker_id = auth.uid())`) bob'un SADECE KENDİ
-- engellediklerini görmesine izin veriyor — alice'in bob'u engellediği
-- satırı bob HİÇ GÖREMİYOR (kendisi blocker değil), bu yüzden alt sorgu
-- her zaman "böyle bir engelleme yok" sonucunu veriyor, kontrol tamamen
-- etkisiz kalıyor. Çözüm: RLS'i bypass eden bir SECURITY DEFINER
-- fonksiyon — ama `user_blocks_select_own`'u gevşetip bob'un "kim beni
-- engelledi" listesini görmesine izin VERMİYORUZ (bu, engelleyeni misilleme
-- riskine açık ederdi, bilinen bir güvenlik/taciz-önleme pratiği) — fonksiyon
-- sadece tek bir boolean döner, tam blok listesini sızdırmaz.
create or replace function public.is_blocked_by(target_user_id uuid)
returns boolean
language sql
stable
security definer set search_path = public
as $$
  select exists (
    select 1 from user_blocks
    where blocker_id = target_user_id and blocked_id = (select auth.uid())
  );
$$;

grant execute on function public.is_blocked_by to authenticated;

drop policy "route_stars_insert_own" on route_stars;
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
        and not public.is_blocked_by(r.creator_id)
    )
  );

drop policy "route_comments_insert_own" on route_comments;
create policy "route_comments_insert_own"
  on route_comments
  for insert
  with check (
    author_id = (select auth.uid())
    and exists (
      select 1 from routes r
      where r.id = route_id
        and r.status = 'published'
        and not public.is_blocked_by(r.creator_id)
    )
  );
