-- ============================================================================
-- 0016_soft_delete_polls.sql
-- Kapsam:
--   1) polls.deleted_at: fiziksel DELETE yerine soft delete (NULL = aktif)
--   2) enforce_poll_immutable_fields: deleted_at guncellemesine izin ver
--   3) RLS: silinmis swayler SELECT sorgularinda hic donmesin
--   4) get_swipe_feed: deleted_at IS NULL filtresi eklendi
--
-- Neden soft delete?
--   Daha once fiziksel silmede coin_transactions/votes trigger'larindaki
--   foreign key kisitlamalari PostgreSQL hatasi veriyordu. Soft delete bu
--   sorunu tamamen ortadan kaldirir: satir veritabaninda kalir, ancak
--   deleted_at IS NULL sartiyla hic bir SELECT'e dahil edilmez.
-- ============================================================================

-- 1) POLLS: soft delete kolonu
alter table public.polls
  add column if not exists deleted_at timestamptz;

comment on column public.polls.deleted_at is
  'Soft delete: NULL ise sway aktif, dolu ise silinmis demektir.';

create index if not exists idx_polls_deleted_at on public.polls (deleted_at)
  where deleted_at is null;

-- 2) enforce_poll_immutable_fields: deleted_at''e izin ver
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
     or new.created_at is distinct from old.created_at
     or new.category_id is distinct from old.category_id then
    raise exception 'Bu anket alanlari degistirilemez; sadece erken kapatma (closed_at) veya silme (deleted_at) yapilabilir';
  end if;
  return new;
end;
$$;

-- 3) RLS: silinmis (deleted_at dolu) swayler hic donmesin
drop policy if exists "Polls are viewable by authenticated users" on public.polls;
create policy "Polls are viewable by authenticated users"
  on public.polls for select
  to authenticated
  using (deleted_at is null);

drop policy if exists "Poll authors can close their own polls early" on public.polls;
create policy "Poll authors can update their own polls"
  on public.polls for update
  to authenticated
  using (auth.uid() = author_id)
  with check (auth.uid() = author_id);

-- 4) get_swipe_feed: deleted_at IS NULL filtresi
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
    and p.deleted_at is null
    and now() < p.closes_at
    and (p_category_id is null or p.category_id = p_category_id)
    and not exists (
      select 1 from public.votes v
      where v.poll_id = p.id and v.voter_id = auth.uid()
    )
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

grant execute on function public.get_swipe_feed(integer, uuid) to authenticated;