/// Uygulama genelinde kullanilan yapilandirma degerleri.
///
/// Supabase URL ve anon key gibi degerler koda gomulmez; `--dart-define`
/// ile build/run zamaninda enjekte edilir. Bu sayede gizli anahtarlar
/// repoya commit edilmez.
///
/// Kullanim:
///   flutter run \
///     --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///     --dart-define=SUPABASE_ANON_KEY=eyJhbGciOi...
///
/// VS Code / Cursor kullaniyorsaniz `.vscode/launch.json` icindeki
/// `toolArgs` alanini kendi degerlerinizle guncelleyebilirsiniz.
class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Gerekli degerlerin build zamaninda saglandigini dogrular.
  /// Eksikse anlasilir bir hata firlatir (uygulama sessizce yanlis
  /// calismak yerine hemen durur).
  static void assertConfigured() {
    assert(
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty,
      'SUPABASE_URL ve SUPABASE_ANON_KEY --dart-define ile saglanmali. '
      'README.md dosyasindaki "Supabase Yapilandirmasi" bolumune bakin.',
    );

    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError(
        'Supabase yapilandirmasi eksik: SUPABASE_URL ve SUPABASE_ANON_KEY '
        '--dart-define parametreleri ile saglanmalidir.',
      );
    }
  }
}
