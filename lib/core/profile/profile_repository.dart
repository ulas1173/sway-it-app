import '../../models/poll.dart';
import '../supabase/supabase_service.dart';

class VoteHistoryEntry {
  final Poll poll;
  final PollOption chosenOption;

  const VoteHistoryEntry({required this.poll, required this.chosenOption});
}

class ProfileRepository {
  Future<bool> hasCreatedPoll(String userId) async {
    final result = await supabase.rpc('has_created_poll', params: {'p_user_id': userId});
    return result as bool;
  }

  Future<String> getUsername(String userId) async {
    final row =
        await supabase.from('profiles').select('username').eq('id', userId).single();
    return row['username'] as String;
  }

  List<Poll> _parsePollsWithOptions(List rows) {
    return rows.cast<Map<String, dynamic>>().map((row) {
      final optionsRaw = (row['poll_options'] as List?) ?? [];
      final options = optionsRaw
          .cast<Map<String, dynamic>>()
          .map((o) => PollOption.fromJson(o))
          .toList();
      return Poll.fromJson(row, options);
    }).toList();
  }

  /// "Açılan Oylamalar" sekmesi: kullanicinin olusturdugu anketler.
  Future<List<Poll>> getCreatedPolls(String userId) async {
    final rows = await supabase
        .from('polls')
        .select('*, poll_options(*)')
        .eq('author_id', userId)
        .order('created_at', ascending: false);
    return _parsePollsWithOptions(rows as List);
  }

  /// "Favoriler" sekmesi: kullanicinin favorilerine ekledigi anketler.
  Future<List<Poll>> getFavoritedPolls(String userId) async {
    final favRows = await supabase
        .from('poll_favorites')
        .select('poll_id')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final pollIds = (favRows as List).map((r) => r['poll_id'] as String).toList();
    if (pollIds.isEmpty) return [];

    final pollRows =
        await supabase.from('polls').select('*, poll_options(*)').inFilter('id', pollIds);
    return _parsePollsWithOptions(pollRows as List);
  }

  /// "Swaylediklerim" sekmesi: kullanicinin SONUCLANMIS anketlere verdigi
  /// oylar. Aktif/devam eden anketlerdeki oylar kasitli olarak gosterilmez.
  Future<List<VoteHistoryEntry>> getVoteHistory(String userId) async {
    final voteRows = await supabase
        .from('votes')
        .select('poll_id, option_id')
        .eq('voter_id', userId)
        .order('created_at', ascending: false);

    final rows = (voteRows as List).cast<Map<String, dynamic>>();
    if (rows.isEmpty) return [];

    final pollIds = rows.map((r) => r['poll_id'] as String).toSet().toList();
    final pollRows =
        await supabase.from('polls').select('*, poll_options(*)').inFilter('id', pollIds);

    final polls = _parsePollsWithOptions(pollRows as List);
    final pollsById = {for (final p in polls) p.id: p};

    final entries = <VoteHistoryEntry>[];
    for (final row in rows) {
      final poll = pollsById[row['poll_id']];
      if (poll == null || !poll.isConcluded) continue; // aktif anketler haric

      PollOption? chosenOption;
      for (final o in poll.options) {
        if (o.id == row['option_id']) {
          chosenOption = o;
          break;
        }
      }
      if (chosenOption == null) continue;

      entries.add(VoteHistoryEntry(poll: poll, chosenOption: chosenOption));
    }
    return entries;
  }

  /// Bir anketin secenek bazli oy sayisi/yuzdesi (get_poll_results RPC'si).
  Future<Map<String, Map<String, dynamic>>> getPollResults(String pollId) async {
    final rows = await supabase.rpc('get_poll_results', params: {'p_poll_id': pollId});
    return {
      for (final r in (rows as List).cast<Map<String, dynamic>>()) r['option_id'] as String: r,
    };
  }
}
