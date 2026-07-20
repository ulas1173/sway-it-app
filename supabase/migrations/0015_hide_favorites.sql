-- ============================================================================
-- 0015_hide_favorites.sql
-- Kapsam:
--   1) profiles tablosuna hide_favorites sütunu eklenecek.
--   2) Kullanıcıların kendi favorilerini gizleme ayarı
-- ============================================================================

alter table public.profiles 
add column if not exists hide_favorites boolean not null default false;

comment on column public.profiles.hide_favorites is 'Kullanıcının favori swaylerini diğer kullanıcılardan gizleyip gizlemediğini belirtir.';
