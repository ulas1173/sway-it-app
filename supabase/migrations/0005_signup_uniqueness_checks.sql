-- ============================================================================
-- 0005_signup_uniqueness_checks.sql
-- Kayit formunda, kullanici gondermeden once email/kullanici adinin daha once
-- alinip alinmadigini kontrol edebilmek icin. Bu fonksiyonlar SADECE true/false
-- dondurur, hicbir kisisel veriyi disari sizdirmaz. anon rolune acik olmasinin
-- sebebi: kullanici henuz giris yapmamisken (kayit ekranindayken) cagrilmalari
-- gerekiyor.
--
-- Not: username icin buyuk/kucuk harf duyarsiz benzersizlik indexi ve karakter
-- kisiti 0004_fix_profiles_schema.sql icinde zaten tanimlandi.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Kullanici adi daha once alinmis mi?
-- ----------------------------------------------------------------------------
create or replace function public.is_username_taken(p_username text)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.profiles where lower(username) = lower(p_username)
  );
$$;

comment on function public.is_username_taken(text) is
  'Kayit formunda kullanici adi cakismasini onceden kontrol etmek icin. '
  'Sadece true/false doner, baska hicbir profil verisi acik etmez.';

revoke all on function public.is_username_taken(text) from public;
grant execute on function public.is_username_taken(text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Email daha once kayitli mi? (auth.users uzerinden kontrol)
-- ----------------------------------------------------------------------------
create or replace function public.is_email_registered(p_email text)
returns boolean
language sql
security definer
set search_path = public, auth
stable
as $$
  select exists (
    select 1 from auth.users where lower(email) = lower(p_email)
  );
$$;

comment on function public.is_email_registered(text) is
  'Kayit formunda email cakismasini onceden kontrol etmek icin. '
  'Sadece true/false doner, auth.users tablosundan baska hicbir veri acik etmez.';

revoke all on function public.is_email_registered(text) from public;
grant execute on function public.is_email_registered(text) to anon, authenticated;
