import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

/// Supabase istemcisinin baslatilmasini ve tek noktadan erisimini saglar.
class SupabaseService {
  SupabaseService._();

  /// `main()` icinde `runApp` cagrilmadan once bir kez cagrilmalidir.
  static Future<void> initialize() async {
    AppConfig.assertConfigured();

    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  }

  /// Uygulama genelinde kullanilacak Supabase istemcisi.
  static SupabaseClient get client => Supabase.instance.client;
}

/// Kisa erisim icin: `supabase.from('profiles')...` gibi kullanilabilir.
SupabaseClient get supabase => SupabaseService.client;
