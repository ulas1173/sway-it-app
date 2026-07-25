-- ============================================================================
-- 0017_hidden_polls.sql
-- Kapsam:
--   1) hidden_polls tablosu: Kullanicilarin kendi gormek istemedigi anketleri
--      gizlemesini saglar.
--   2) RLS: sadece kendi gizlediklerini gorebilir ve yonetebilir.
--   3) get_swipe_feed guncellemesi: gizlenmis anketler swipe destesine dahil edilmez.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.hidden_polls (
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  poll_id UUID NOT NULL REFERENCES public.polls(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, poll_id)
);

ALTER TABLE public.hidden_polls ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage their own hidden_polls"
  ON public.hidden_polls FOR ALL
  USING (auth.uid() = user_id);

-- get_swipe_feed guncellemesi:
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
    and not exists (
      select 1 from public.hidden_polls hp
      where hp.poll_id = p.id and hp.user_id = auth.uid()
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
