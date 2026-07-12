import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase/supabase_service.dart';

/// Supabase Auth işlemlerini tek noktadan yönetir.
/// UI katmanı Supabase istemcisiyle doğrudan konuşmaz, bu sınıf üzerinden gider.
class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;

  /// Auth durumundaki değişiklikleri (giriş, çıkış, token yenileme) yayınlar.
  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  /// Kayıt formunu göndermeden önce kullanıcı adının alınıp alınmadığını kontrol eder.
  Future<bool> isUsernameTaken(String username) async {
    final result = await _client.rpc('is_username_taken', params: {'p_username': username});
    return result as bool;
  }

  /// Kayıt formunu göndermeden önce e-postanın kayıtlı olup olmadığını kontrol eder.
  Future<bool> isEmailRegistered(String email) async {
    final result = await _client.rpc('is_email_registered', params: {'p_email': email});
    return result as bool;
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    await _client.auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
    );
  }

  Future<void> signIn({required String identifier, required String password}) async {
    final email = await _resolveEmail(identifier);
    if (email == null) {
      // Kullanici adi bulunamadi. Sifre hatasiyla AYNI mesaji uretmek icin
      // Supabase'in kendi "gecersiz giris" hatasini taklit ediyoruz - boylece
      // disaridan "kullanici adi mi yanlis, sifre mi yanlis" ayirt edilemez.
      throw const AuthException('Invalid login credentials');
    }
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  /// Girdi bir email ise (@ iceriyorsa) oldugu gibi doner; degilse kullanici
  /// adi olarak kabul edip resolve_login_email RPC'si ile email'e cevirir.
  Future<String?> _resolveEmail(String identifier) async {
    if (identifier.contains('@')) return identifier;

    final result = await _client.rpc(
      'resolve_login_email',
      params: {'p_username': identifier},
    );
    return result as String?;
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}

/// Varsayılan repository örneği; SupabaseService.initialize() sonrası kullanılabilir.
final authRepository = AuthRepository(SupabaseService.client);
