-- ============================================================================
-- 0001_init_schema.sql
-- Sway Up - Baslangic veritabani semasi
-- Kapsam: kullanici profilleri, SwayCoin cuzdani, anketler (polls),
-- anket secenekleri (poll_options), oylar (votes)
--
-- Urun konsepti: Kullanicilar bir soru + gorsel paylasir (A/B karsilastirma
-- ya da tekli Evet/Hayir anketi). Diger kullanicilar bu kartlari saga/sola
-- kaydirarak oy verir. SwayCoin, boost gibi ozellikler icin harcanan
-- uygulama-ici sanal para birimidir.
-- ============================================================================

create extension if not exists "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1) PROFILES
-- auth.users ile bire bir eslenir (id = auth.users.id).
-- ----------------------------------------------------------------------------
create table if not exists public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  username      text not null unique check (char_length(trim(username)) between 3 and 24),
  avatar_url    text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

comment on table public.profiles is 'Kullanici profil bilgileri (kullanici adi, avatar).';

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row
  execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 2) WALLETS + COIN_TRANSACTIONS
-- Her kullanicinin bir SwayCoin bakiyesi vardir. Bakiye asla dogrudan
-- update edilmez; sadece public.apply_coin_transaction(...) fonksiyonu
-- uzerinden degistirilir, boylece her degisim coin_transactions'a
-- kaydedilmis olur (denetlenebilir/tutarli bakiye).
-- ----------------------------------------------------------------------------
create table if not exists public.wallets (
  user_id       uuid primary key references public.profiles (id) on delete cascade,
  balance       bigint not null default 0 check (balance >= 0),
  updated_at    timestamptz not null default now()
);

comment on table public.wallets is 'Kullanicinin guncel SwayCoin bakiyesi.';

drop trigger if exists trg_wallets_updated_at on public.wallets;
create trigger trg_wallets_updated_at
  before update on public.wallets
  for each row
  execute function public.set_updated_at();

create table if not exists public.coin_transactions (
  id            bigint generated always as identity primary key,
  user_id       uuid not null references public.profiles (id) on delete cascade,
  amount        bigint not null check (amount <> 0), -- pozitif: kazanc, negatif: harcama
  reason        text not null check (
    reason in ('signup_bonus', 'boost_spend', 'vote_reward', 'admin_adjustment')
  ),
  related_poll_id uuid, -- boost_spend gibi durumlarda ilgili anketi isaretlemek icin (FK asagida)
  created_at    timestamptz not null default now()
);

comment on table public.coin_transactions is 'Her bakiye degisiminin denetlenebilir kaydi (ledger).';

create index if not exists idx_coin_transactions_user on public.coin_transactions (user_id);

-- Bakiyeyi guvenli sekilde degistiren tek giris noktasi.
-- security definer: RLS'i bypass eder ama sadece bu fonksiyon araciligiyla
-- cagrilabilir, boylece istemci wallets tablosuna dogrudan yazamaz.
create or replace function public.apply_coin_transaction(
  p_user_id uuid,
  p_amount bigint,
  p_reason text,
  p_related_poll_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_new_balance bigint;
begin
  insert into public.wallets (user_id, balance)
  values (p_user_id, 0)
  on conflict (user_id) do nothing;

  update public.wallets
  set balance = balance + p_amount
  where user_id = p_user_id
  returning balance into v_new_balance;

  if v_new_balance < 0 then
    raise exception 'Yetersiz SwayCoin bakiyesi (kullanici: %, istenen: %)', p_user_id, p_amount;
  end if;

  insert into public.coin_transactions (user_id, amount, reason, related_poll_id)
  values (p_user_id, p_amount, p_reason, p_related_poll_id);
end;
$$;

-- Yeni kullanici kayit olduginda profil + cuzdan olusturur ve hos geldin bonusu verir.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_username text;
begin
  v_username := coalesce(
    new.raw_user_meta_data ->> 'username',
    'user_' || substr(new.id::text, 1, 8)
  );

  insert into public.profiles (id, username)
  values (new.id, v_username)
  on conflict (id) do nothing;

  perform public.apply_coin_transaction(new.id, 100, 'signup_bonus');

  return new;
end;
$$;

drop trigger if exists trg_on_auth_user_created on auth.users;
create trigger trg_on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();

-- ----------------------------------------------------------------------------
-- 3) POLLS + POLL_OPTIONS
-- poll_type: 'ab' (iki secenekli karsilastirma) | 'single' (evet/hayir anketi)
-- ----------------------------------------------------------------------------
create table if not exists public.polls (
  id            uuid primary key default gen_random_uuid(),
  author_id     uuid not null references public.profiles (id) on delete cascade,
  poll_type     text not null check (poll_type in ('ab', 'single')),
  question      text not null check (char_length(trim(question)) between 1 and 200),
  is_anonymous  boolean not null default false, -- true ise UI'da yazar adi gizlenir
  created_at    timestamptz not null default now()
);

comment on table public.polls is 'Kullanicilarin olusturdugu A/B veya tekli oylama anketleri.';
comment on column public.polls.is_anonymous is 'Yazar veritabaninda her zaman tutulur; bu alan sadece goruntulemede gizleme icin kullanilir.';

create index if not exists idx_polls_author on public.polls (author_id);
create index if not exists idx_polls_created_at on public.polls (created_at desc);

-- related_poll_id FK'ini simdi ekliyoruz (polls tablosu artik var).
alter table public.coin_transactions
  drop constraint if exists fk_coin_transactions_poll;
alter table public.coin_transactions
  add constraint fk_coin_transactions_poll
  foreign key (related_poll_id) references public.polls (id) on delete set null;

create table if not exists public.poll_options (
  id            uuid primary key default gen_random_uuid(),
  poll_id       uuid not null references public.polls (id) on delete cascade,
  option_key    text not null check (option_key in ('A', 'B', 'YES', 'NO')),
  label         text,
  image_url     text,
  constraint uq_poll_option unique (poll_id, option_key)
);

comment on table public.poll_options is 'Bir anketin secenekleri (A/B icin gorselli iki secenek, single icin YES/NO).';

create index if not exists idx_poll_options_poll on public.poll_options (poll_id);

-- Bir anketin option_key kombinasyonunun poll_type ile tutarli olmasini garanti eder:
-- 'ab' -> sadece A ve B, 'single' -> sadece YES ve NO.
create or replace function public.check_poll_option_matches_type()
returns trigger
language plpgsql
as $$
declare
  v_poll_type text;
begin
  select poll_type into v_poll_type from public.polls where id = new.poll_id;

  if v_poll_type = 'ab' and new.option_key not in ('A', 'B') then
    raise exception 'ab tipi anketlerde secenek A veya B olmalidir';
  elsif v_poll_type = 'single' and new.option_key not in ('YES', 'NO') then
    raise exception 'single tipi anketlerde secenek YES veya NO olmalidir';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_check_poll_option_type on public.poll_options;
create trigger trg_check_poll_option_type
  before insert or update on public.poll_options
  for each row
  execute function public.check_poll_option_matches_type();

-- ----------------------------------------------------------------------------
-- 4) VOTES
-- Bir kullanici bir ankete sadece bir kez oy verebilir.
-- ----------------------------------------------------------------------------
create table if not exists public.votes (
  id            bigint generated always as identity primary key,
  poll_id       uuid not null references public.polls (id) on delete cascade,
  voter_id      uuid not null references public.profiles (id) on delete cascade,
  option_id     uuid not null references public.poll_options (id) on delete cascade,
  created_at    timestamptz not null default now(),
  constraint uq_vote_per_poll unique (poll_id, voter_id)
);

comment on table public.votes is 'Kullanicilarin anketlere verdigi oylar (kaydirma sonucu).';

create index if not exists idx_votes_poll on public.votes (poll_id);
create index if not exists idx_votes_voter on public.votes (voter_id);

-- option_id, gercekten poll_id'ye ait olmali (baska bir anketin secenegiyle oy verilemez).
create or replace function public.check_vote_option_belongs_to_poll()
returns trigger
language plpgsql
as $$
declare
  v_option_poll_id uuid;
begin
  select poll_id into v_option_poll_id from public.poll_options where id = new.option_id;

  if v_option_poll_id is distinct from new.poll_id then
    raise exception 'Secenek (option_id) bu ankete (poll_id) ait degil';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_check_vote_option on public.votes;
create trigger trg_check_vote_option
  before insert on public.votes
  for each row
  execute function public.check_vote_option_belongs_to_poll();

-- Anlik oylama istatistikleri icin: her secenegin oy sayisi ve yuzdesi.
create or replace view public.poll_option_results as
select
  po.poll_id,
  po.id as option_id,
  po.option_key,
  count(v.id) as vote_count,
  case
    when sum(count(v.id)) over (partition by po.poll_id) = 0 then 0
    else round(
      100.0 * count(v.id) / sum(count(v.id)) over (partition by po.poll_id),
      1
    )
  end as vote_percentage
from public.poll_options po
left join public.votes v on v.option_id = po.id
group by po.poll_id, po.id, po.option_key;

comment on view public.poll_option_results is 'Her anket secenegi icin oy sayisi ve yuzdesi (canli istatistik).';

-- ============================================================================
-- ROW LEVEL SECURITY (RLS)
-- ============================================================================
alter table public.profiles enable row level security;
alter table public.wallets enable row level security;
alter table public.coin_transactions enable row level security;
alter table public.polls enable row level security;
alter table public.poll_options enable row level security;
alter table public.votes enable row level security;

-- PROFILES: herkes goruntuleyebilir, sadece kendi profilini olusturur/gunceller.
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

-- WALLETS: kullanici sadece kendi bakiyesini gorebilir. Insert/update
-- istemciden yapilamaz; sadece apply_coin_transaction() (security definer) yazar.
drop policy if exists "Users can view their own wallet" on public.wallets;
create policy "Users can view their own wallet"
  on public.wallets for select
  to authenticated
  using (auth.uid() = user_id);

-- COIN_TRANSACTIONS: kullanici sadece kendi islem gecmisini gorebilir.
drop policy if exists "Users can view their own coin transactions" on public.coin_transactions;
create policy "Users can view their own coin transactions"
  on public.coin_transactions for select
  to authenticated
  using (auth.uid() = user_id);

-- POLLS: herkes tum anketleri gorebilir (public feed); kullanici sadece
-- kendi anketini olusturabilir.
drop policy if exists "Polls are viewable by authenticated users" on public.polls;
create policy "Polls are viewable by authenticated users"
  on public.polls for select
  to authenticated
  using (true);

drop policy if exists "Users can create their own polls" on public.polls;
create policy "Users can create their own polls"
  on public.polls for insert
  to authenticated
  with check (auth.uid() = author_id);

-- POLL_OPTIONS: anketlerle birlikte herkese acik; sadece anketin sahibi
-- kendi anketine secenek ekleyebilir.
drop policy if exists "Poll options are viewable by authenticated users" on public.poll_options;
create policy "Poll options are viewable by authenticated users"
  on public.poll_options for select
  to authenticated
  using (true);

drop policy if exists "Poll authors can add options to their own polls" on public.poll_options;
create policy "Poll authors can add options to their own polls"
  on public.poll_options for insert
  to authenticated
  with check (
    exists (
      select 1 from public.polls
      where polls.id = poll_options.poll_id
        and polls.author_id = auth.uid()
    )
  );

-- VOTES: kullanici sadece kendi oylarini gorebilir/olusturabilir.
drop policy if exists "Users can view their own votes" on public.votes;
create policy "Users can view their own votes"
  on public.votes for select
  to authenticated
  using (auth.uid() = voter_id);

drop policy if exists "Users can cast their own votes" on public.votes;
create policy "Users can cast their own votes"
  on public.votes for insert
  to authenticated
  with check (auth.uid() = voter_id);
