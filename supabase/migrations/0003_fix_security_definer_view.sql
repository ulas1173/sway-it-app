-- ============================================================================
-- 0003_fix_security_definer_view.sql
-- Supabase Advisor uyarisi (CRITICAL - Security Definer View) icin duzeltme.
--
-- Sorun: public.poll_option_results view'i varsayilan olarak view sahibinin
-- (postgres) yetkisiyle calisiyordu, bu da votes tablosundaki RLS'i
-- (kullanicilar sadece kendi oylarini gorebilir) bypass ediyordu. Herhangi bir
-- authenticated kullanici, view'i sorgulayarak baskalarinin hangi secenege
-- oy verdigini gorebilirdi.
--
-- Cozum: View'i kaldirip, yerine sadece TOPLU istatistik (oy sayisi/yuzde)
-- dondüren, bireysel oy bilgisini asla acik etmeyen bir SECURITY DEFINER
-- fonksiyon ekliyoruz. Boylece hem RLS ihlali olmuyor hem de anlik istatistik
-- ozelligi (Faz 3) calismaya devam ediyor.
-- ============================================================================

drop view if exists public.poll_option_results;

create or replace function public.get_poll_results(p_poll_id uuid)
returns table (
  option_id       uuid,
  option_key      text,
  vote_count      bigint,
  vote_percentage numeric
)
language sql
security definer
set search_path = public
stable
as $$
  select
    po.id as option_id,
    po.option_key,
    count(v.id) as vote_count,
    case
      when sum(count(v.id)) over () = 0 then 0
      else round(100.0 * count(v.id) / sum(count(v.id)) over (), 1)
    end as vote_percentage
  from public.poll_options po
  left join public.votes v on v.option_id = po.id
  where po.poll_id = p_poll_id
  group by po.id, po.option_key;
$$;

comment on function public.get_poll_results(uuid) is
  'Bir anketin secenek bazli oy sayisi ve yuzdesini dondurur. '
  'Bireysel oy/oylayan bilgisini ASLA dondurmez - sadece toplu istatistik. '
  'security definer olmasinin sebebi votes tablosundaki "sadece kendi oyunu '
  'gor" RLS kisitini agregat sayim icin guvenli sekilde asmak.';

-- search_path yukarida sabitlendigi ve fonksiyon hicbir yazma islemi yapmadigi
-- (sadece select/aggregate) icin bu security definer kullanimi guvenlidir.

revoke all on function public.get_poll_results(uuid) from public;
grant execute on function public.get_poll_results(uuid) to authenticated;
