import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase/supabase_service.dart';

class VoteRepository {
  Future<void> castVote({required String pollId, required String optionId}) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Oy vermek icin giris yapilmis olmali');
    }

    // ignoreDuplicates: ayni ankete ikinci kez oy denemesi (ornegin feed'de
    // yanlislikla tekrar gosterilen bir anket) hata firlatmak yerine sessizce
    // yok sayilir - boylece UI akisi (geri al butonu vb.) bozulmaz.
    await supabase.from('votes').upsert(
      {
        'poll_id': pollId,
        'voter_id': userId,
        'option_id': optionId,
      },
      onConflict: 'poll_id,voter_id',
      ignoreDuplicates: true,
    );
  }

  /// Kullanicinin bu ankete verdigi oyu geri alir ("undo"). 0010 migration'i
  /// ile eklenen DELETE RLS politikasi sayesinde bu islem calisir; ilgili
  /// trigger de verilen +1 SwayCoin odulunu otomatik olarak geri alir.
  Future<void> undoVote({required String pollId}) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;

    await supabase.from('votes').delete().eq('poll_id', pollId).eq('voter_id', userId);
  }

  /// Kullanicinin bu ankete daha once verdigi oyun option_id'sini dondurur,
  /// hic oy vermediyse null doner.
  Future<String?> getMyVote(String pollId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final row = await supabase
        .from('votes')
        .select('option_id')
        .eq('poll_id', pollId)
        .eq('voter_id', userId)
        .maybeSingle();
    return row?['option_id'] as String?;
  }
}

final voteRepositoryProvider = Provider<VoteRepository>((ref) => VoteRepository());
