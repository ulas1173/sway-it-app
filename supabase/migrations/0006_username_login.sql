-- ============================================================================
-- 0006_username_login.sql
-- Kullanici adiyla giris yapabilmek icin: Supabase Auth sadece email ile
-- giris yapabiliyor, bu yuzden once kullanici adindan email'i cozuyoruz.
--
-- Guvenlik notu: Bu fonksiyon "bu kullanici adi var mi" bilgisini islevsel
-- olarak acik ediyor (email'i dondurerek). Enumeration riskini azaltmak icin
-- istemci tarafinda (Flutter), kullanici adi bulunamadiginda da, sifre yanlis
-- oldugunda da AYNI genel hata mesaji gosterilir - boylece kullanici adinin
-- var olup olmadigi disaridan ayirt edilemez.
-- ============================================================================

create or replace function public.resolve_login_email(p_username text)
returns text
language sql
security definer
set search_path = public, auth
stable
as $$
  select u.email
  from public.profiles p
  join auth.users u on u.id = p.id
  where lower(p.username) = lower(p_username)
  limit 1;
$$;

comment on function public.resolve_login_email(text) is
  'Kullanici adiyla giris yapabilmek icin, kullanici adindan email cozer. '
  'Sadece login akisinda kullanilir; istemci bulunamama durumunu sifre '
  'hatasiyla ayni genel mesajla gostermelidir (enumeration onlemi).';

revoke all on function public.resolve_login_email(text) from public;
grant execute on function public.resolve_login_email(text) to anon, authenticated;
