import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../supabase/supabase_service.dart';

List<Poll> _parseSwipeFeedRows(
  List pollRows,
  List optionsRaw, {
  Map<String, String> usernamesById = const {},
}) {
  final optionsByPoll = <String, List<PollOption>>{};
  for (final row in optionsRaw.cast<Map<String, dynamic>>()) {
    final option = PollOption.fromJson(row);
    final pollId = row['poll_id'] as String;
    optionsByPoll.putIfAbsent(pollId, () => []).add(option);
  }

  return pollRows.cast<Map<String, dynamic>>().map((row) {
    return Poll.fromJson(
      row,
      optionsByPoll[row['id']] ?? [],
      authorUsername: usernamesById[row['author_id']],
    );
  }).toList();
}

Future<Map<String, String>> _fetchUsernames(List<String> authorIds) async {
  if (authorIds.isEmpty) return {};
  final rows = await supabase.from('profiles').select('id, username').inFilter('id', authorIds);
  return {
    for (final row in (rows as List).cast<Map<String, dynamic>>())
      row['id'] as String: row['username'] as String,
  };
}

/// Kullanicinin daha once oy verdigi anketlerin id'leri. Sunucudaki
/// get_swipe_feed zaten oylananlari haric tutmali; bu, RPC'nin eski bir
/// surumu calisiyor olsa bile "ayni anket tekrar cikti" hatasini kesin
/// olarak engelleyen istemci tarafi guvenlik agi.
Future<Set<String>> fetchMyVotedPollIds() async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return {};
  final rows = await supabase.from('votes').select('poll_id').eq('voter_id', userId);
  return (rows as List).map((r) => r['poll_id'] as String).toSet();
}

/// Swipe (Tinder tarzi) besleme: get_swipe_feed() RPC'sinden anket id'lerini
/// alir, sonra bunlara ait secenekleri (poll_options) tek sorguda ceker.
/// autoDispose: kullanici bu ekrandan cikinca cache temizlenir, geri
/// donuldugunde taze bir feed cekilir.
final swipeFeedProvider = FutureProvider.autoDispose<List<Poll>>((ref) async {
  final pollsRaw = await supabase.rpc('get_swipe_feed', params: {'p_limit': 20});
  final votedIds = await fetchMyVotedPollIds();
  final pollRows = (pollsRaw as List)
      .cast<Map<String, dynamic>>()
      .where((p) => !votedIds.contains(p['id'] as String))
      .toList();

  if (pollRows.isEmpty) return [];

  final pollIds = pollRows.map((p) => p['id'] as String).toList();
  final authorIds = pollRows.map((p) => p['author_id'] as String).toSet().toList();
  final optionsRaw = await supabase.from('poll_options').select().inFilter('poll_id', pollIds);
  final usernamesById = await _fetchUsernames(authorIds);

  return _parseSwipeFeedRows(pollRows, optionsRaw as List, usernamesById: usernamesById);
});

/// Kesfet gridinden bir ankete dokunulunca cagrilir: SADECE o kategoriden
/// anket getirir (devamlilik icin), ve tiklanan anket sonuclarda varsa
/// (yani hala oylanabilirse) listenin basina alinir.
Future<List<Poll>> fetchCategoryScopedSwipeFeed({
  required String categoryId,
  String? initialPollId,
}) async {
  final pollsRaw = await supabase.rpc(
    'get_swipe_feed',
    params: {'p_limit': 20, 'p_category_id': categoryId},
  );
  final votedIds = await fetchMyVotedPollIds();
  final pollRows = (pollsRaw as List)
      .cast<Map<String, dynamic>>()
      .where((p) => !votedIds.contains(p['id'] as String))
      .toList();

  if (pollRows.isEmpty) return [];

  final pollIds = pollRows.map((p) => p['id'] as String).toList();
  final authorIds = pollRows.map((p) => p['author_id'] as String).toSet().toList();
  final optionsRaw = await supabase.from('poll_options').select().inFilter('poll_id', pollIds);
  final usernamesById = await _fetchUsernames(authorIds);

  final polls = _parseSwipeFeedRows(pollRows, optionsRaw as List, usernamesById: usernamesById);

  if (initialPollId != null) {
    final index = polls.indexWhere((p) => p.id == initialPollId);
    if (index > 0) {
      final tapped = polls.removeAt(index);
      polls.insert(0, tapped);
    }
  }

  return polls;
}
