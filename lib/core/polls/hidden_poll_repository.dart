import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/poll.dart';
import '../supabase/supabase_service.dart';
import 'swipe_feed_provider.dart' show fetchUsernames;

class HiddenPollRepository {
  Future<void> hidePoll(String pollId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;
    
    await supabase.from('hidden_polls').upsert({
      'user_id': userId,
      'poll_id': pollId,
    }, onConflict: 'user_id, poll_id');
  }

  Future<Set<String>> getHiddenPollIds() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return {};
    
    final rows = await supabase
        .from('hidden_polls')
        .select('poll_id')
        .eq('user_id', userId);
        
    return (rows as List).map((r) => r['poll_id'] as String).toSet();
  }

  Future<void> unhidePoll(String pollId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;
    
    await supabase
        .from('hidden_polls')
        .delete()
        .eq('user_id', userId)
        .eq('poll_id', pollId);
  }

  Future<List<Poll>> getHiddenPolls({int offset = 0, int limit = 20}) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return [];
    
    final rows = await supabase
        .from('hidden_polls')
        .select('poll_id, polls(*, poll_options(*))')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
        
    if (rows.isEmpty) return [];

    final pollRows = (rows as List).map((r) => r['polls'] as Map<String, dynamic>).toList();
    
    final authorIds = pollRows.map((p) => p['author_id'] as String).toSet().toList();
    final usernamesById = await fetchUsernames(authorIds);

    return pollRows.map((row) {
      final optionsRaw = (row['poll_options'] as List?) ?? [];
      final options = optionsRaw.cast<Map<String, dynamic>>().map((o) => PollOption.fromJson(o)).toList();
      return Poll.fromJson(
        row,
        options,
        authorUsername: usernamesById[row['author_id']],
      );
    }).toList();
  }
}

final hiddenPollRepositoryProvider = Provider((ref) => HiddenPollRepository());
