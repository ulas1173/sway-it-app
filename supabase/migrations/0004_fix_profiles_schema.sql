-- ============================================================================
-- 0004_fix_profiles_schema.sql
-- Kok neden: public.profiles tablosu, projenin cok daha once terk edilmis bir
-- "dating app" denemesinden kalma farkli bir yapiyla zaten olusturulmustu
-- (name/birth_date/bio/gender gibi kolonlarla, "username" kolonu olmadan).
-- 0001 migration'i "create table if not exists" kullandigi icin bu eski
-- tabloyu degistirmeden atladi.
--
-- Beta asamasinda gercek/degerli kullanici verisi olmadigi icin en guvenli
-- cozum: profiles tablosunu tamamen yenileyip dogru semayla yeniden kurmak
-- ve ona bagli FK/RLS'leri onarmak.
--
-- Bu migration ayrica kullanici adi kurallarini da uyguluyor:
--   - Buyuk/kucuk harf farki gozetilmez ("Mert" ve "mert" ayni kabul edilir)
--   - Sadece harf, rakam, alt cizgi (_) ve nokta (.) icerebilir
--   - 3-24 karakter arasi olmalidir
-- ============================================================================

drop table if exists public.profiles cascade;

create table public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  username      text not null check (
    char_length(trim(username)) between 3 and 24
    and username ~ '^[a-zA-Z0-9_.]+$'
  ),
  avatar_url    text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

comment on table public.profiles is 'Kullanici profil bilgileri (kullanici adi, avatar).';
comment on column public.profiles.username is
  'Sadece harf/rakam/alt cizgi/nokta icerebilir, 3-24 karakter. Benzersizlik '
  'profiles_username_lower_idx uzerinden buyuk/kucuk harf duyarsiz saglanir.';

create unique index if not exists profiles_username_lower_idx
  on public.profiles (lower(username));

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row
  execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- profiles cascade ile silindiginde, ona referans veren diger tablolardaki
-- FK constraint'leri de otomatik silindi. Simdi geri ekliyoruz.
-- ----------------------------------------------------------------------------
alter table public.wallets
  drop constraint if exists wallets_user_id_fkey;
alter table public.wallets
  add constraint wallets_user_id_fkey
  foreign key (user_id) references public.profiles (id) on delete cascade;

alter table public.coin_transactions
  drop constraint if exists coin_transactions_user_id_fkey;
alter table public.coin_transactions
  add constraint coin_transactions_user_id_fkey
  foreign key (user_id) references public.profiles (id) on delete cascade;

alter table public.polls
  drop constraint if exists polls_author_id_fkey;
alter table public.polls
  add constraint polls_author_id_fkey
  foreign key (author_id) references public.profiles (id) on delete cascade;

alter table public.votes
  drop constraint if exists votes_voter_id_fkey;
alter table public.votes
  add constraint votes_voter_id_fkey
  foreign key (voter_id) references public.profiles (id) on delete cascade;

-- ----------------------------------------------------------------------------
-- RLS: tablo yeniden yaratildigi icin RLS ayari da sifirlandi, tekrar aciyoruz.
-- ----------------------------------------------------------------------------
alter table public.profiles enable row level security;

drop policy if exists "Profiles are viewable by authenticated users" on public.profiles;
create policy "Profiles are viewable by authenticated users"
  on public.profiles for select
  to authenticated
  using (true);

drop policy if exists "Users can insert their own profile" on public.profiles;
create policy "Users can insert their own profile"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);
