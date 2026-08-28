-- Backlog: "hotness'ın TAM formülü uygulanmadı" —
-- wilson_lower_bound(star_count, view_count) × time_decay(age_hours)
-- Sprint 2.2'de sadece Hacker News gravity'ye (star_count üzerinden)
-- basitleştirilmişti çünkü `view_count` hiç TAKİP EDİLMİYORDU. Bu
-- migration önce görüntülenme sayacını ekliyor, sonra hotness formülünü
-- gerçek Wilson skorunu içerecek şekilde genişletiyor.

-- ============================================================
-- 1. view_count sütunu + artırma RPC'si
-- ============================================================

alter table routes add column view_count integer not null default 0;

-- Rota detay ekranı her açıldığında çağrılır (bkz.
-- RouteDetailController._loadDetail). Bilinçli olarak BASİT: aynı
-- kullanıcının/cihazın tekrar tekrar açması ayrı sayılmıyor (dedup/rate-
-- limit yok) — spekülatif bir kötüye kullanım önleme katmanı gerçek bir
-- kötüye kullanım GÖRÜLMEDEN eklenmiyor (CLAUDE.md'nin genel ilkesi).
-- Sadece YAYINLANMIŞ rotalarda sayılır — taslak/kaldırılmış bir rotanın
-- (id'sini bir şekilde bilen biri tarafından) görüntülenme sayısı hotness
-- hesabına hiç girmemeli.
create or replace function public.increment_route_view(p_route_id uuid)
returns void
language sql
security definer set search_path = public
as $$
  update routes
  set view_count = view_count + 1
  where id = p_route_id and status = 'published';
$$;

grant execute on function public.increment_route_view to authenticated, anon;

-- ============================================================
-- 2. Wilson skoru alt sınırı (95% güven aralığı) — Reddit/HN'nin
-- yorum/gönderi sıralamasında kullandığı standart formül.
-- ============================================================
create or replace function public.wilson_lower_bound(
  p_positive integer,
  p_total integer
)
returns double precision
language sql
immutable
as $$
  select case
    when p_total <= 0 then 0
    else (
      (phat + z2 / (2 * p_total) -
        z * sqrt((phat * (1 - phat) + z2 / (4 * p_total)) / p_total))
      / (1 + z2 / p_total)
    )
  end
  from (
    select
      1.959963985 as z,
      1.959963985 ^ 2 as z2,
      -- star_count teorik olarak view_count'u aşamaz (bir yıldız bir
      -- görüntülemeyi gerektirir) ama view_count bu sütun EKLENMEDEN
      -- ÖNCE var olan yıldızları saymadığından (geriye dönük backfill
      -- yok, bkz. aşağıdaki not), eski rotalarda star_count > view_count
      -- olabilir — `least` ile p oranının 1'i aşmasını (ve sqrt'nin
      -- negatif girdi alıp NaN dönmesini) engeller.
      least(p_positive, p_total)::double precision / p_total as phat
  ) params
$$;

-- ============================================================
-- 3. hotness formülünü genişlet — artık gerçek Wilson skoru kullanıyor.
-- ============================================================
--
-- BİLİNEN GERİYE DÖNÜK SINIRLAMA: bu migration'dan ÖNCE yıldızlanmış
-- rotaların view_count'u sıfırdan başlıyor (geçmiş görüntülemeler hiç
-- kaydedilmedi) — bu yüzden mevcut rotalarda star_count > view_count
-- durumu normal, `wilson_lower_bound`'un `least()` koruması TAM DA bunun
-- için var. Yeni görüntülemeler zamanla view_count'u gerçek değerine
-- yaklaştıracak, geriye dönük bir backfill YAPILMADI (yapılacak veri
-- zaten hiç kaydedilmemişti).
create or replace function public.recompute_route_hotness()
returns void
language sql
security definer set search_path = public
as $$
  update routes
  set hotness = public.wilson_lower_bound(star_count, view_count) / power(
    greatest(extract(epoch from (now() - created_at)) / 3600.0, 0) + 2,
    1.5
  )
  where status = 'published';
$$;
