-- ============================================================================
-- 0012_follows_realtime_and_search.sql
-- Kapsam:
--   1) follows tablosunu supabase_realtime yayinina ekliyoruz - 0011'de
--      wallets icin yapilan ayni duzeltme (bkz. o dosyadaki not). Bu sayede
--      Profil sayfasindaki Takipci/Takip Edilen sayaclari, .stream() ile
--      canli izlenebiliyor (walletBalanceProvider ile ayni desen).
--   2) Kullanici adi (profiles.username) ve anket sorusu (polls.question)
--      uzerinde ILIKE ile arama yapilacagi icin (Kesfet > arama), buyuk
--      tablolarda performansi korumak amaciyla pg_trgm tabanli GIN indexleri
--      ekliyoruz. Mevcut RLS politikalari (select using true) zaten arama
--      sorgularini guvenli sekilde calistirmaya yetiyor; ek bir RPC/policy
--      gerekmiyor.
-- ============================================================================

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'follows'
  ) then
    alter publication supabase_realtime add table public.follows;
  end if;
end $$;

create extension if not exists pg_trgm;

create index if not exists idx_profiles_username_trgm
  on public.profiles using gin (username gin_trgm_ops);

create index if not exists idx_polls_question_trgm
  on public.polls using gin (question gin_trgm_ops);
