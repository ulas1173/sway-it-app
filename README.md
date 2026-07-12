# sway_it_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Supabase Yapılandırması

Bu proje backend olarak [Supabase](https://supabase.com) kullanır.

### 1. Veritabanı şemasını uygulama

`supabase/migrations/` klasöründeki SQL dosyaları Supabase CLI ile projenize uygulanır:

```bash
# Supabase CLI kurulu değilse: https://supabase.com/docs/guides/cli
supabase login
supabase link --project-ref <PROJECT_REF>
supabase db push
```

Alternatif olarak, migration dosyalarının içeriğini Supabase Dashboard →
SQL Editor'e kopyalayıp sırasıyla (`0001_init_schema.sql`,
`0002_storage_avatars.sql`) çalıştırabilirsiniz.

### 2. Uygulamayı Supabase bilgileriyle çalıştırma

Supabase URL ve anon key'i koda gömmek yerine `--dart-define` ile veriyoruz:

```bash
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://<PROJECT_REF>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<ANON_KEY>
```

Bu değerleri Supabase Dashboard → Project Settings → API sayfasından
alabilirsiniz.

VS Code / Cursor kullanıyorsanız `.vscode/launch.json.example` dosyasını
`.vscode/launch.json` olarak kopyalayıp kendi değerlerinizi girin
(`launch.json` gizli anahtar içerdiği için `.gitignore`'da tutulur).

### 3. Profil fotoğrafları (Storage)

Fotoğraflar `avatars` adlı public bucket'ta, `avatars/{user_id}/dosya.jpg`
yolu altında saklanır. Kullanıcılar sadece kendi klasörlerine
yükleme/güncelleme/silme yapabilir; okuma herkese açıktır. Detaylar için
`supabase/migrations/0002_storage_avatars.sql` dosyasına bakın.
