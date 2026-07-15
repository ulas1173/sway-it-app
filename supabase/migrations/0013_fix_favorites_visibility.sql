-- ============================================================================
-- 0013_fix_favorites_visibility.sql
-- KRITIK GUVENLIK DUZELTMESI
--
-- Sorun: 0007_poll_lifecycle_and_visibility.sql'de oylar (votes) icin
-- "sadece SONUCLANMIS anketlerdeki oylar, en az 1 anket acmis kullanicilara
-- gorunur" kurali dogru sekilde eklenmisti (bkz. is_poll_open kontrolu).
-- Ancak favoriler (poll_favorites) icin AYNI kural eksik birakilmisti -
-- "Favorites of poll-creators are publicly viewable" policy'si is_poll_open
-- kontrolu YAPMIYORDU. Sonuc: en az 1 anket acmis herhangi bir kullanici,
-- baskalarinin HALA AKTIF/oylanabilir anketlerdeki favorilerini de
-- gorebiliyordu - bu da votes tablosundaki gizlilik kurallariyla dogrudan
-- tutarsizdi (bir anket aktifken kimin favoriledigi gizli olmali).
--
-- Duzeltme: Ayni kurali (sadece SONUCLANMIS anketler icin gorunurluk)
-- favoriler icin de uyguluyoruz.
-- ============================================================================

drop policy if exists "Favorites of poll-creators are publicly viewable" on public.poll_favorites;
create policy "Favorites of poll-creators are publicly viewable"
  on public.poll_favorites for select
  to authenticated
  using (
    not public.is_poll_open(poll_id)
    and public.has_created_poll(user_id)
  );
