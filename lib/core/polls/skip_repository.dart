import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase/supabase_service.dart';

/// Kullanicinin swipe feed'inde yukarı kaydırarak pas geçtiği anketlerin
/// Supabase'e kaydedilmesini ve geri alınmasını yönetir.
class SkipRepository {
  const SkipRepository();

  /// Kullanıcının bir anketi pas geçtiğini kaydeder.
  ///
  /// Zaten pas geçilmişse (duplicate primary key) `upsert` sayesinde
  /// sessizce başarılı sayılır — idempotent.
  Future<void> skipPoll(String pollId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;

    await supabase.from('poll_skips').upsert(
      {'user_id': userId, 'poll_id': pollId},
      onConflict: 'user_id,poll_id',
    );
  }

  /// Pas geçme işlemini geri alır (Undo Skip).
  ///
  /// Kayıt yoksa (zaten silinmiş veya hiç yazılmamış) hata fırlatmaz.
  Future<void> cancelSkip(String pollId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;

    await supabase
        .from('poll_skips')
        .delete()
        .eq('user_id', userId)
        .eq('poll_id', pollId);
  }
}

final skipRepositoryProvider = Provider<SkipRepository>(
  (_) => const SkipRepository(),
);
