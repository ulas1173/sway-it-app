import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) => authRepository);

/// Auth durumundaki her değişiklikte (giriş/çıkış) yeniden yayın yapar.
/// UI, bu provider'ı dinleyerek giriş yapılmış mı değil mi kararını verir.
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).onAuthStateChange;
});

/// Şu anki kullanıcıyı (varsa) doğrudan verir; null ise giriş yapılmamıştır.
final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateProvider).valueOrNull;
  return authState?.session?.user ?? ref.watch(authRepositoryProvider).currentUser;
});
