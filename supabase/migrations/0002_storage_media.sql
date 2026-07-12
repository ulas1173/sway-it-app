-- ============================================================================
-- 0002_storage_media.sql
-- Profil fotograflari ve anket (poll) gorselleri icin Storage bucket'lari
--
-- Dosya yolu konvansiyonlari:
--   avatars/{user_id}/{dosya_adi}
--   poll-media/{user_id}/{poll_id}/{option_key}.jpg
-- Bu konvansiyonlar sayesinde policy'ler storage.foldername(name) ile
-- kullanicinin sadece kendi klasorune yazabildigini garanti eder.
-- ============================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'avatars',
  'avatars',
  true,
  5242880, -- 5 MB
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'poll-media',
  'poll-media',
  true, -- anket gorselleri feed'de herkese acik gorunur
  8388608, -- 8 MB
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- ----------------------------------------------------------------------------
-- AVATARS policies
-- ----------------------------------------------------------------------------
drop policy if exists "Avatar images are publicly readable" on storage.objects;
create policy "Avatar images are publicly readable"
  on storage.objects for select
  to authenticated
  using (bucket_id = 'avatars');

drop policy if exists "Users can upload their own avatar" on storage.objects;
create policy "Users can upload their own avatar"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Users can update their own avatar" on storage.objects;
create policy "Users can update their own avatar"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Users can delete their own avatar" on storage.objects;
create policy "Users can delete their own avatar"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- ----------------------------------------------------------------------------
-- POLL-MEDIA policies
-- ----------------------------------------------------------------------------
drop policy if exists "Poll media is publicly readable" on storage.objects;
create policy "Poll media is publicly readable"
  on storage.objects for select
  to authenticated
  using (bucket_id = 'poll-media');

drop policy if exists "Users can upload media for their own polls" on storage.objects;
create policy "Users can upload media for their own polls"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'poll-media'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Users can update media for their own polls" on storage.objects;
create policy "Users can update media for their own polls"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'poll-media'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'poll-media'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Users can delete media for their own polls" on storage.objects;
create policy "Users can delete media for their own polls"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'poll-media'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
