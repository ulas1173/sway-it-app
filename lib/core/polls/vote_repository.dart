import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase/supabase_service.dart';

class VoteRepository {
  Future<void> castVote({required String pollId, required String optionId}) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Oy vermek icin giris yapilmis olmali');
    }

    await supabase.from('votes').insert({
      'poll_id': pollId,
      'voter_id': userId,
      'option_id': optionId,
    });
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
