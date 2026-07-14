-- ============================================================================
-- 0010_follows_undo_and_vote_rewards.sql
-- Kapsam:
--   1) follows: kullanicilar birbirini takip edebilir
--   2) votes: kendi oyunu silebilme (Sway ekraninda "geri al" butonu icin)
--   3) Her oy (+1) / geri alinan oy (-1) icin otomatik SwayCoin odulu -
--      apply_coin_transaction'i GUVENLI sekilde (sadece trigger uzerinden,
--      istemciden degil) tetikleyerek
--   4) get_swipe_feed: kategoriye gore devam edebilme (Kesfet'ten bir
--      ankete dokunulunca ayni kategoriden swipe'a kesintisiz devam icin)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) FOLLOWS
-- ----------------------------------------------------------------------------
create table if not exists public.follows (
  follower_id  uuid not null references public.profiles (id) on delete cascade,
  followed_id  uuid not null references public.profiles (id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (follower_id, followed_id),
  constraint no_self_follow check (follower_id <> followed_id)
);

comment on table public.follows is 'Kullanicilarin birbirini takip etme iliskisi.';

create index if not exists idx_follows_followed on public.follows (followed_id);

alter table public.follows enable row level security;

drop policy if exists "Follows are viewable by authenticated users" on public.follows;
create policy "Follows are viewable by authenticated users"
  on public.follows for select
  to authenticated
  using (true);

drop policy if exists "Users can follow others" on public.follows;
create policy "Users can follow others"
  on public.follows for insert
  to authenticated
  with check (auth.uid() = follower_id);

drop policy if exists "Users can unfollow" on public.follows;
create policy "Users can unfollow"
  on public.follows for delete
  to authenticated
  using (auth.uid() = follower_id);

-- ----------------------------------------------------------------------------
-- 2) VOTES: kendi oyunu silebilme (undo / geri alma)
-- ----------------------------------------------------------------------------
drop policy if exists "Users can delete their own votes" on public.votes;
create policy "Users can delete their own votes"
  on public.votes for delete
  to authenticated
  using (auth.uid() = voter_id);

-- ----------------------------------------------------------------------------
-- 3) Her oy icin +1, geri alinan oy icin -1 SwayCoin.
-- Bu fonksiyonlar SECURITY DEFINER oldugu ve trigger uzerinden calistigi icin
-- apply_coin_transaction'i (istemciden dogrudan cagrilamayan, 0009'da
-- kilitlenen fonksiyonu) guvenli sekilde tetikleyebiliyor.
-- Not: Oyla -> geri al -> tekrar oyla dongusu net coin kazanci SIFIR'dir
-- (her defasinda +1/-1 birbirini goturur), yani bu bir "coin farm" acigi
-- degildir - sadece son birakilan oy icin +1 kalici olur.
-- ----------------------------------------------------------------------------
create or replace function public.reward_vote_coin()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.apply_coin_transaction(new.voter_id, 1, 'vote_reward', new.poll_id);
  return new;
end;
$$;

drop trigger if exists trg_reward_vote_coin on public.votes;
create trigger trg_reward_vote_coin
  after insert on public.votes
  for each row
  execute function public.reward_vote_coin();

create or replace function public.reverse_vote_coin()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.apply_coin_transaction(old.voter_id, -1, 'vote_reward', old.poll_id);
  return old;
end;
$$;

drop trigger if exists trg_reverse_vote_coin on public.votes;
create trigger trg_reverse_vote_coin
  after delete on public.votes
  for each row
  execute function public.reverse_vote_coin();

revoke all on function public.reward_vote_coin() from public;
revoke all on function public.reverse_vote_coin() from public;

-- ----------------------------------------------------------------------------
-- 4) get_swipe_feed: kategoriye gore devam edebilme icin p_category_id
-- parametresi eklendi. Eski imzayi (tek parametreli) once kaldiriyoruz ki
-- iki farkli fonksiyon ayni isimle belirsizlik yaratmasin.
-- ----------------------------------------------------------------------------
drop function if exists public.get_swipe_feed(integer);

create or replace function public.get_swipe_feed(
  p_limit integer default 20,
  p_category_id uuid default null
)
returns setof public.polls
language sql
stable
as $$
  select p.*
  from public.polls p
  where p.author_id <> auth.uid()
    and p.closed_at is null
    and now() < p.closes_at
    and (p_category_id is null or p.category_id = p_category_id)
    and not exists (
      select 1 from public.votes v
      where v.poll_id = p.id and v.voter_id = auth.uid()
    )
  order by
    (
      p_category_id is null
      and p.category_id in (
        select ucp.category_id from public.user_category_preferences ucp
        where ucp.user_id = auth.uid()
      )
    ) desc,
    random()
  limit p_limit;
$$;

comment on function public.get_swipe_feed(integer, uuid) is
  'Swipe besleme: p_category_id verilirse SADECE o kategoriden getirir '
  '(Kesfet gridinden bir ankete dokunup ayni kategoride devam etmek icin). '
  'Verilmezse genel "for you" davranisi (tercih edilen kategoriler once) devam eder.';

revoke all on function public.get_swipe_feed(integer, uuid) from public;
revoke all on function public.get_swipe_feed(integer, uuid) from anon;
grant execute on function public.get_swipe_feed(integer, uuid) to authenticated;
