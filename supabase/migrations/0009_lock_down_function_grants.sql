-- ============================================================================
-- 0009_lock_down_function_grants.sql
-- KRITIK GUVENLIK DUZELTMESI
--
-- Sorun: public.apply_coin_transaction() SECURITY DEFINER olarak RLS'i
-- bypass ediyor ve wallets/coin_transactions tablolarina dogrudan yaziyor.
-- Ancak olusturuldugunda hicbir REVOKE/GRANT yapilmamisti - Postgres'te bir
-- fonksiyon varsayilan olarak PUBLIC'e (yani herkese, giris yapmis her
-- kullaniciya) EXECUTE yetkisiyle olusur. Bu da, herhangi bir authenticated
-- kullanicinin bu fonksiyonu DOGRUDAN cagirarak (Supabase RPC uzerinden)
-- kendine ya da baskasina keyfi miktarda SwayCoin verebilmesi/baskasinin
-- bakiyesini sifirlayabilmesi anlamina geliyordu.
--
-- Duzeltme: Bu fonksiyon SADECE veritabani icinden (handle_new_user gibi
-- baska SECURITY DEFINER fonksiyonlar araciligiyla) cagrilmali, hicbir
-- istemci rolune (anon/authenticated/public) dogrudan EXECUTE yetkisi
-- verilmemeli. Fonksiyon sahibi (owner) rolun kendi cagrilari bundan
-- etkilenmez, sadece disaridan RPC ile erisim kapanir.
-- ============================================================================

revoke all on function public.apply_coin_transaction(uuid, bigint, text, uuid) from public;
revoke all on function public.apply_coin_transaction(uuid, bigint, text, uuid) from anon;
revoke all on function public.apply_coin_transaction(uuid, bigint, text, uuid) from authenticated;

-- ----------------------------------------------------------------------------
-- Hijyen: RLS'i bypass etmeyen (dolayisiyla kritik olmayan) ama yine de
-- PUBLIC'e acik kalmis fonksiyonlari da netlik icin authenticated'a daraltiyoruz.
-- ----------------------------------------------------------------------------
revoke all on function public.get_swipe_feed(integer) from public;
revoke all on function public.get_swipe_feed(integer) from anon;
grant execute on function public.get_swipe_feed(integer) to authenticated;

revoke all on function public.has_created_poll(uuid) from public;
grant execute on function public.has_created_poll(uuid) to authenticated;

revoke all on function public.is_poll_open(uuid) from public;
grant execute on function public.is_poll_open(uuid) to authenticated;
