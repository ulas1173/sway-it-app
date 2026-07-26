-- ============================================================================
-- 0016_poll_skips.sql
-- Kapsam:
--   1) poll_skips: kullanicinin yukarı kaydırarak pas geçtiği anketler.
--      Aynı anket aynı kullanıcıya bir daha gösterilmez.
--   2) get_swipe_feed() güncelleniyor: pas geçilen anketler filtreye ekleniyor.
--   3) polls.skip_count: analitik için denormalize sayaç (trigger ile).
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) POLL_SKIPS TABLOSU
-- ----------------------------------------------------------------------------
create table if not exists public.poll_skips (
  user_id    uuid not null references public.profiles (id) on delete cascade,
  poll_id    uuid not null references public.polls (id)    on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, poll_id)
);

comment on table public.poll_skips is
  'Kullanicinin swipe feed''inde yukarı kaydırarak pas geçtiği anketler. '
  'Aynı anket aynı kullanıcıya bir daha gösterilmez (get_swipe_feed filtresi).';

alter table public.poll_skips enable row level security;

-- Kullanıcı yalnızca kendi skip kayıtlarını yönetebilir (insert + delete için)
drop policy if exists "Users can manage their own skips" on public.poll_skips;
create policy "Users can manage their own skips"
  on public.poll_skips for all
  to authenticated
  using  (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- get_swipe_feed EXISTS sorgusunda kullanılan bileşik indeks
create index if not exists idx_poll_skips_user_poll
  on public.poll_skips (user_id, poll_id);

-- ----------------------------------------------------------------------------
-- 2) POLLS: skip_count sayaç kolonu (analitik, denormalize)
-- ----------------------------------------------------------------------------
alter table public.polls
  add column if not exists skip_count integer not null default 0;

comment on column public.polls.skip_count is
  'Kaç kullanicinin bu anketi pas geçtiğini gösteren denormalize sayaç. '
  'trg_increment_skip_count trigger''i tarafından güncellenir.';

-- Trigger fonksiyonu: skip eklenince sayacı artır
create or replace function public.increment_skip_count()
returns trigger
language plpgsql
as $$
begin
  update public.polls
  set skip_count = skip_count + 1
  where id = new.poll_id;
  return new;
end;
$$;

drop trigger if exists trg_increment_skip_count on public.poll_skips;
create trigger trg_increment_skip_count
  after insert on public.poll_skips
  for each row execute function public.increment_skip_count();

-- Trigger fonksiyonu: skip silinince (undo) sayacı azalt — sıfırın altına inmez
create or replace function public.decrement_skip_count()
returns trigger
language plpgsql
as $$
begin
  update public.polls
  set skip_count = greatest(0, skip_count - 1)
  where id = old.poll_id;
  return old;
end;
$$;

drop trigger if exists trg_decrement_skip_count on public.poll_skips;
create trigger trg_decrement_skip_count
  after delete on public.poll_skips
  for each row execute function public.decrement_skip_count();

-- ----------------------------------------------------------------------------
-- 3) GET_SWIPE_FEED() GÜNCELLENİYOR
--    Pas geçilen anketler artık feed'den filtreleniyor.
-- ----------------------------------------------------------------------------
create or replace function public.get_swipe_feed(p_limit integer default 20)
returns setof public.polls
language sql
stable
as $$
  select p.*
  from public.polls p
  where p.author_id <> auth.uid()
    and p.closed_at is null
    and now() < p.closes_at
    -- Zaten oy verdikleri hariç (mevcut)
    and not exists (
      select 1 from public.votes v
      where v.poll_id = p.id and v.voter_id = auth.uid()
    )
    -- Pas geçtikleri hariç (YENİ)
    and not exists (
      select 1 from public.poll_skips s
      where s.poll_id = p.id and s.user_id = auth.uid()
    )
  order by
    -- Tercih edilen kategoriler önce (mevcut)
    (p.category_id in (
      select ucp.category_id from public.user_category_preferences ucp
      where ucp.user_id = auth.uid()
    )) desc,
    random()
  limit p_limit;
$$;

comment on function public.get_swipe_feed(integer) is
  'Swipe bolumu icin: tercih edilen kategoriler once, kendi anketleri, '
  'zaten oylananlar ve pas gecilenler haric, rastgele siralanmis anket listesi.';

grant execute on function public.get_swipe_feed(integer) to authenticated;
