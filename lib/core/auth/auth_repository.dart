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

  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}

/// Varsayılan repository örneği; SupabaseService.initialize() sonrası kullanılabilir.
final authRepository = AuthRepository(SupabaseService.client);
