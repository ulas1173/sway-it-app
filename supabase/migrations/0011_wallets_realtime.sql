-- ============================================================================
-- 0011_wallets_realtime.sql
-- CoinBalanceChip, wallets tablosunu .stream() ile canli izliyor. Ancak
-- wallets tablosu hic supabase_realtime yayinina (publication) eklenmemisti -
-- bu da ara sira "hata" ikonu ya da hic guncellenmeyen bakiye olarak
-- kendini gosterebiliyordu. Simdi ekliyoruz.
-- ============================================================================

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'wallets'
  ) then
    alter publication supabase_realtime add table public.wallets;
  end if;
end $$;
