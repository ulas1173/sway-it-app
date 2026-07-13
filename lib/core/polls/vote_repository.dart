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
}

final voteRepositoryProvider = Provider<VoteRepository>((ref) => VoteRepository());
