-- ============================================================================
-- 0007_poll_lifecycle_and_visibility.sql
-- Kapsam:
--   1) Anketlere yasam dongusu ekleniyor: sabit sure sonunda otomatik kapanir
--      (varsayilan 48 saat), acan kisi isterse erken de kapatabilir.
--   2) Kapanan (sonuclanmis) anketlerde verilen oylar, SADECE en az 1 anket
--      acmis kullanicilarin profilinde, herkese acik olarak gorunebilir hale
--      geliyor (aktif anketlerdeki oylar HER ZAMAN gizli kalir).
--   3) Favoriler tablosu ekleniyor, ayni gorunurluk kurali onun icin de gecerli.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) POLLS: yasam dongusu kolonlari
-- ----------------------------------------------------------------------------
alter table public.polls
  add column if not exists closes_at timestamptz not null default (now() + interval '48 hours');

alter table public.polls
  add column if not exists closed_at timestamptz;

comment on column public.polls.closes_at is 'Anketin otomatik kapanacagi zaman (varsayilan: olusturuldugu andan 48 saat sonra).';
comment on column public.polls.closed_at is 'Anket sahibi tarafindan erken kapatildiysa doldurulur. NULL ise erken kapatilmamis demektir.';

-- Bir ankete hala oy verilebilir mi? (kapanmamis mi?)
create or replace function public.is_poll_open(p_poll_id uuid)
returns boolean
language sql
stable
as $$
  select (closed_at is null and now() < closes_at)
  from public.polls
  where id = p_poll_id;
$$;

-- Bu kullanici en az 1 anket acmis mi? (profil gorunurluk kurallari icin)
create or replace function public.has_created_poll(p_user_id uuid)
returns boolean
language sql
stable
as $$
  select exists (select 1 from public.polls where author_id = p_user_id);
$$;

-- ----------------------------------------------------------------------------
-- Anket sahibi SADECE closed_at alanini guncelleyebilir (erken kapatma).
-- Soru/tip/yazar gibi alanlarin sonradan degistirilmesi (manipulasyonu
-- onlemek icin) engellenir.
-- ----------------------------------------------------------------------------
create or replace function public.enforce_poll_immutable_fields()
returns trigger
language plpgsql
as $$
begin
  if new.author_id is distinct from old.author_id
     or new.poll_type is distinct from old.poll_type
     or new.question is distinct from old.question
     or new.is_anonymous is distinct from old.is_anonymous
     or new.closes_at is distinct from old.closes_at
     or new.created_at is distinct from old.created_at then
    raise exception 'Bu anket alanlari degistirilemez; sadece erken kapatma (closed_at) yapilabilir';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_poll_immutable_fields on public.polls;
create trigger trg_poll_immutable_fields
  before update on public.polls
  for each row
  execute function public.enforce_poll_immutable_fields();

drop policy if exists "Poll authors can close their own polls early" on public.polls;
create policy "Poll authors can close their own polls early"
  on public.polls for update
  to authenticated
  using (auth.uid() = author_id)
  with check (auth.uid() = author_id);

-- ----------------------------------------------------------------------------
-- VOTES: kapanmis ankete oy verilemez.
-- ----------------------------------------------------------------------------
create or replace function public.check_poll_not_concluded()
returns trigger
language plpgsql
as $$
begin
  if not public.is_poll_open(new.poll_id) then
    raise exception 'Bu anket sonuclanmis, artik oy verilemez';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_check_poll_not_concluded on public.votes;
create trigger trg_check_poll_not_concluded
  before insert on public.votes
  for each row
  execute function public.check_poll_not_concluded();

-- ----------------------------------------------------------------------------
-- VOTES: profil gorunurlugu. Mevcut "sadece kendi oyunu gor" politikasi
-- KALIYOR (her zaman kendi oylarini gorebilirsin). Buna EK olarak: bir
-- kullanici en az 1 anket acmissa VE oy verdigi anket sonuclanmissa, bu oy
-- baskalarina da gorunur olur (permissive policy'ler OR ile birlesir).
-- ----------------------------------------------------------------------------
drop policy if exists "Concluded votes of poll-creators are publicly viewable" on public.votes;
create policy "Concluded votes of poll-creators are publicly viewable"
  on public.votes for select
  to authenticated
  using (
    not public.is_poll_open(poll_id)
    and public.has_created_poll(voter_id)
  );

-- ----------------------------------------------------------------------------
-- 3) FAVORITES
-- ----------------------------------------------------------------------------
create table if not exists public.poll_favorites (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  poll_id     uuid not null references public.polls (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, poll_id)
);

comment on table public.poll_favorites is 'Kullanicilarin favorilere ekledigi anketler.';

create index if not exists idx_poll_favorites_poll on public.poll_favorites (poll_id);

alter table public.poll_favorites enable row level security;

-- Kendi favorilerini her zaman gorebilir/ekleyebilir/silebilir.
drop policy if exists "Users can manage their own favorites" on public.poll_favorites;
create policy "Users can manage their own favorites"
  on public.poll_favorites for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Votes ile ayni kural: en az 1 anket acmis kullanicinin favorileri de
-- baskalarina gorunur olur.
drop policy if exists "Favorites of poll-creators are publicly viewable" on public.poll_favorites;
create policy "Favorites of poll-creators are publicly viewable"
  on public.poll_favorites for select
  to authenticated
  using (public.has_created_poll(user_id));
