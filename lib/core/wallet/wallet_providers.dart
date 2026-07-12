import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../supabase/supabase_service.dart';

/// Giriş yapmış kullanıcının SwayCoin bakiyesini canlı olarak (realtime) izler.
/// Kullanıcı giriş yapmamışsa null yayınlar.
final walletBalanceProvider = StreamProvider<int?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(null);

  return supabase
      .from('wallets')
      .stream(primaryKey: ['user_id'])
      .eq('user_id', user.id)
      .map((rows) => rows.isEmpty ? 0 : (rows.first['balance'] as num).toInt());
});
