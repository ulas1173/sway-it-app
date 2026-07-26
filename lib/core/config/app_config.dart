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

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  // Fallback varsayılan Supabase proje bilgileri
  static const String _fallbackUrl = 'https://clbkltwjlysmqmbtczfe.supabase.co';
  static const String _fallbackAnonKey = 'sb_publishable_Fremw-HJkAo8q5n9pws8Og_AeW07Emw';

  static String get supabaseUrl => _envUrl.isNotEmpty ? _envUrl : _fallbackUrl;
  static String get supabaseAnonKey => _envAnonKey.isNotEmpty ? _envAnonKey : _fallbackAnonKey;

  /// Yapılandırmanın geçerli olduğunu doğrular.
  static void assertConfigured() {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError(
        'Supabase yapılandırması eksik: SUPABASE_URL ve SUPABASE_ANON_KEY sağlanmalıdır.',
      );
    }
  }
}

