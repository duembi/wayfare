-- Faz 4, Sprint 4.4'ün "bilerek kapsam dışı bırakılanlar" listesindeki
-- "Moderatör atama/kaldırma için bir admin aracı yok" maddesi — şimdiye
-- kadar `profiles.role`'ü SADECE `service_role` (elle SQL/Supabase
-- Studio) değiştirebiliyordu. Bu migration, MEVCUT bir moderatörün
-- BAŞKA bir kullanıcıyı moderatöre yükseltmesine/geri almasına izin
-- verir — ilk moderatörün atanması hâlâ `service_role` gerektirir
-- (kimse kendi kendini ilk moderatör yapamaz, bkz. 0014_moderation.sql'in
-- KRİTİK güvenlik notu), bu SADECE ondan SONRAKİ atamaları
-- kolaylaştırır.

-- `0014_moderation.sql`'in AYNI dersi: tablo-geneli bir GRANT yerine
-- SADECE `role` sütununa, `authenticated`'a — RLS `using`/`with check`'i
-- ile birleşince kimin GERÇEKTEN hangi satırı değiştirebileceği
-- kısıtlanıyor.
grant update (role) on public.profiles to authenticated;

-- [KRİTİK — güvenlik, canlı test edilip DÜZELTİLDİ] RLS politikaları AYNI
-- komut (UPDATE) için PERMISSIVE'tir — yani BİRBİRİNE OR'lanır, AND'e
-- DEĞİL. `profiles_update_own` (`0002_profiles.sql`) `using/with check
-- (auth.uid() = id)` — role sütununu HİÇ kısıtlamıyor. Yukarıdaki GRANT
-- eklenince, bu ESKİ politika (aşağıdaki YENİ politikaya hiç
-- BAKMADAN) herhangi bir kullanıcının role dahil KENDİ satırının HER
-- SÜTUNUNU değiştirmesine izin veriyordu — GERÇEK bir pgTAP testiyle
-- (`moderator_admin_tool_test.sql`) yakalandı: sıradan bir kullanıcı
-- kendini moderatöre yükseltebiliyordu. Düzeltme: `profiles_update_own`ın
-- `with check`'ine role'ün STOK (mevcut, DEĞİŞMEMİŞ) değerle AYNI kalması
-- şartı eklendi — bu politika ARTIK role değişikliğine hiç izin vermiyor,
-- role SADECE aşağıdaki `profiles_update_role_moderator` politikasından
-- geçebilir.
drop policy "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles
  for update
  using (auth.uid() = id)
  with check (
    auth.uid() = id
    and role = (select p.role from public.profiles p where p.id = auth.uid())
  );

-- SADECE mevcut bir moderatör, BAŞKA bir kullanıcının rolünü
-- değiştirebilir. `auth.uid() <> id` şartı BİLEREK var: bir moderatörün
-- KENDİ rolünü bu yoldan değiştirmesini (yanlışlıkla kendini
-- düşürmesini) engeller — kendi rolünü değiştirmek istiyorsa yine
-- `service_role` gerekir, aynı "ilk moderatör" kısıtının devamı.
create policy "profiles_update_role_moderator"
  on profiles
  for update
  using (
    id <> (select auth.uid())
    and exists (
      select 1 from profiles p
      where p.id = (select auth.uid()) and p.role = 'moderator'
    )
  )
  with check (
    id <> (select auth.uid())
    and exists (
      select 1 from profiles p
      where p.id = (select auth.uid()) and p.role = 'moderator'
    )
  );
