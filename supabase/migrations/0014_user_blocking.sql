-- ============================================================================
-- 0014_user_blocking.sql
-- Kapsam:
--   1) blocks: kullanicilarin birbirini engellemesi
--   2) RLS: engelleme gizli islemdir, sadece kendi engellediklerini gorebilir
--   3) Engelleme sonrasi karsilikli takip iliskisini otomatik koparan trigger
--   4) get_swipe_feed: engellenen/engelleyen kullanicilarin anketlerini haric tut
--   5) is_blocked_either_way: herhangi bir yonde engel var mi kontrol fonksiyonu
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) BLOCKS TABLOSU
-- ----------------------------------------------------------------------------
create table if not exists public.blocks (
  blocker_id  uuid not null references public.profiles (id) on delete cascade,
  blocked_id  uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint no_self_block check (blocker_id <> blocked_id)
);

comment on table public.blocks is 'Kullanicilarin birbirini engelleme iliskisi. Gizli bir islemdir: sadece engelleyen kendi listesini gorebilir.';

create index if not exists idx_blocks_blocked on public.blocks (blocked_id);

alter table public.blocks enable row level security;

-- SELECT: sadece kendi engellediklerini gorebilir (engelleme gizli bir islem)
drop policy if exists "Users can view their own blocks" on public.blocks;
create policy "Users can view their own blocks"
  on public.blocks for select
  to authenticated
  using (auth.uid() = blocker_id);

-- INSERT: sadece kendisi adina engelleme yapabilir
drop policy if exists "Users can block others" on public.blocks;
create policy "Users can block others"
  on public.blocks for insert
  to authenticated
  with check (auth.uid() = blocker_id);

-- DELETE: engeli kaldirabilen sadece engelleyen kisinin kendisidir
drop policy if exists "Users can unblock" on public.blocks;
create policy "Users can unblock"
  on public.blocks for delete
  to authenticated
  using (auth.uid() = blocker_id);

-- ----------------------------------------------------------------------------
-- 2) OTOMATIK TAKIP KOPARMASI
-- Bir kullanici birini engelleyince, aralarindaki karsilikli takip iliskisi
-- (her iki yon) otomatik olarak silinir.
-- ----------------------------------------------------------------------------
create or replace function public.unfollow_on_block()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- Engelleme sonrasi her iki yondeki takip iliskisini sil
  delete from public.follows
  where (follower_id = new.blocker_id and followed_id = new.blocked_id)
     or (follower_id = new.blocked_id and followed_id = new.blocker_id);
  return new;
end;
$$;

drop trigger if exists trg_unfollow_on_block on public.blocks;
create trigger trg_unfollow_on_block
  after insert on public.blocks
  for each row
  execute function public.unfollow_on_block();

revoke all on function public.unfollow_on_block() from public;

-- ----------------------------------------------------------------------------
-- 3) get_swipe_feed: engellenen/engelleyen kullanicilarin anketlerini haric tut
-- Mevcut imzayi koruyoruz (p_limit integer, p_category_id uuid).
-- ----------------------------------------------------------------------------
drop function if exists public.get_swipe_feed(integer, uuid);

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
    -- Engelleme filtresi: anketin sahibi auth.uid() tarafindan engellendiyse
    -- ya da auth.uid()'yi engellemisse bu anketi gosterme
    and not exists (
      select 1 from public.blocks b
      where (b.blocker_id = auth.uid() and b.blocked_id = p.author_id)
         or (b.blocker_id = p.author_id and b.blocked_id = auth.uid())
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
  'Swipe besleme: engellenen/engelleyen kullanicilarin anketlerini haric tutar. '
  'p_category_id verilirse SADECE o kategoriden getirir. '
  'Verilmezse genel "for you" davranisi (tercih edilen kategoriler once) devam eder.';

revoke all on function public.get_swipe_feed(integer, uuid) from public;
revoke all on function public.get_swipe_feed(integer, uuid) from anon;
grant execute on function public.get_swipe_feed(integer, uuid) to authenticated;

-- ----------------------------------------------------------------------------
-- 4) is_blocked_either_way: herhangi bir yonde engel var mi?
-- Flutter tarafinda profil acilmadan once kontrol icin kullanilir.
-- SECURITY DEFINER gerekmez: kullanici kendi auth.uid()'siyle sorgu atabilir
-- ve blocks RLS zaten sadece kendi engellediklerini gosterir; iki yonu kontrol
-- etmek icin ise SECURITY DEFINER gerekir (karsi tarafin engeli gorunmez).
-- ----------------------------------------------------------------------------
create or replace function public.is_blocked_either_way(other_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.blocks b
    where (b.blocker_id = auth.uid() and b.blocked_id = other_user_id)
       or (b.blocker_id = other_user_id and b.blocked_id = auth.uid())
  );
$$;

comment on function public.is_blocked_either_way(uuid) is
  'auth.uid() ile other_user_id arasinda herhangi bir yonde engel var mi kontrol eder. '
  'SECURITY DEFINER: karsi tarafin engeli RLS uzerinden gorunmez, bu yuzden '
  'her iki yonu kontrol edebilmek icin yukseltilmis izin gerekir.';

revoke all on function public.is_blocked_either_way(uuid) from public;
revoke all on function public.is_blocked_either_way(uuid) from anon;
grant execute on function public.is_blocked_either_way(uuid) to authenticated;
