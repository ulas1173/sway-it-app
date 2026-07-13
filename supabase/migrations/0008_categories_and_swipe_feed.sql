-- ============================================================================
-- 0008_categories_and_swipe_feed.sql
-- Kapsam:
--   1) categories: anketlerin ait oldugu kategori (Giyim, Elektronik, vb.)
--   2) polls.category_id: her anket bir kategoriye ait olmak zorunda
--   3) user_category_preferences: kullanicinin ilgi alani sectigi kategoriler
--   4) get_swipe_feed(): swipe (Tinder tarzi) bolumu icin, kullanicinin tercih
--      ettigi kategorilerdeki anketleri once gosteren, oy verdigi/kendi actigi
--      anketleri haric tutan, sunucu tarafinda calisan feed fonksiyonu
--
-- Not: Anasayfadaki kategori sekmeli 2'li grid (kesif ekrani) icin ayri bir
-- RPC gerekmiyor - Flutter tarafi dogrudan
--   select * from polls where category_id = X order by created_at desc
-- sorgusunu, mevcut "Polls are viewable by authenticated users" RLS
-- politikasi altinda calistirabilir.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) CATEGORIES
-- ----------------------------------------------------------------------------
create table if not exists public.categories (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique,
  name        text not null,
  created_at  timestamptz not null default now()
);

comment on table public.categories is 'Anketlerin siniflandirildigi sabit kategori listesi (Giyim, Elektronik, vb.).';

alter table public.categories enable row level security;

drop policy if exists "Categories are viewable by authenticated users" on public.categories;
create policy "Categories are viewable by authenticated users"
  on public.categories for select
  to authenticated
  using (true);

-- Baslangic kategorileri. Yeni kategori eklemek icin simdilik SQL Editor
-- kullanilabilir (admin panel/RPC ileride eklenebilir).
insert into public.categories (slug, name) values
  ('giyim', 'Giyim'),
  ('elektronik', 'Elektronik'),
  ('yasam', 'Yaşam'),
  ('guzellik', 'Güzellik'),
  ('spor', 'Spor'),
  ('yemek', 'Yemek'),
  ('ev-dekorasyon', 'Ev Dekorasyonu'),
  ('diger', 'Diğer')
on conflict (slug) do nothing;

-- ----------------------------------------------------------------------------
-- 2) POLLS: kategori zorunlu hale getiriliyor
-- ----------------------------------------------------------------------------
alter table public.polls
  add column if not exists category_id uuid references public.categories (id);

update public.polls
set category_id = (select id from public.categories where slug = 'diger')
where category_id is null;

alter table public.polls
  alter column category_id set not null;

create index if not exists idx_polls_category on public.polls (category_id);

-- enforce_poll_immutable_fields fonksiyonuna category_id'yi de ekleyelim -
-- anket acildiktan sonra kategorisi de degistirilemesin (0007'de tanimlanmisti).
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
    raise exception 'Bu anket alanlari degistirilemez; sadece erken kapatma (closed_at) yapilabilir';
  end if;
  return new;
end;
$$;

-- ----------------------------------------------------------------------------
-- 3) USER_CATEGORY_PREFERENCES
-- ----------------------------------------------------------------------------
create table if not exists public.user_category_preferences (
  user_id      uuid not null references public.profiles (id) on delete cascade,
  category_id  uuid not null references public.categories (id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (user_id, category_id)
);

comment on table public.user_category_preferences is 'Kullanicinin profilinde sectigi ilgi alani kategorileri; swipe feed siralamasinda kullanilir.';

alter table public.user_category_preferences enable row level security;

drop policy if exists "Users can manage their own category preferences" on public.user_category_preferences;
create policy "Users can manage their own category preferences"
  on public.user_category_preferences for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 4) SWIPE FEED
-- Disari veri sizdirmadan (guvenli), su kurallarla anket getirir:
--   - Kendi actigi anketler haric
--   - Zaten oy verdigi anketler haric
--   - Sonuclanmis (kapali) anketler haric
--   - Tercih ettigi kategorilerdeki anketler ONCE, digerleri sonra
--   - Ayni oncelik grubu icinde rastgele siralama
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
    and not exists (
      select 1 from public.votes v
      where v.poll_id = p.id and v.voter_id = auth.uid()
    )
  order by
    (p.category_id in (
      select ucp.category_id from public.user_category_preferences ucp
      where ucp.user_id = auth.uid()
    )) desc,
    random()
  limit p_limit;
$$;

comment on function public.get_swipe_feed(integer) is
  'Swipe (Tinder tarzi) bolumu icin: tercih edilen kategoriler once, kendi '
  'anketleri ve zaten oylananlar haric, rastgele siralanmis anket listesi.';

grant execute on function public.get_swipe_feed(integer) to authenticated;
