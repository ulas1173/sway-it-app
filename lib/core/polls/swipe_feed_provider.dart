import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../supabase/supabase_service.dart';

/// Swipe (Tinder tarzi) besleme: get_swipe_feed() RPC'sinden anket id'lerini
/// alir, sonra bunlara ait secenekleri (poll_options) tek sorguda ceker.
/// autoDispose: kullanici bu ekrandan cikinca cache temizlenir, geri
/// donuldugunde taze bir feed cekilir.
final swipeFeedProvider = FutureProvider.autoDispose<List<Poll>>((ref) async {
  final pollsRaw = await supabase.rpc('get_swipe_feed', params: {'p_limit': 20});
  final pollRows = (pollsRaw as List).cast<Map<String, dynamic>>();

  if (pollRows.isEmpty) return [];

  final pollIds = pollRows.map((p) => p['id'] as String).toList();
  final optionsRaw = await supabase.from('poll_options').select().inFilter('poll_id', pollIds);

  final optionsByPoll = <String, List<PollOption>>{};
  for (final row in (optionsRaw as List).cast<Map<String, dynamic>>()) {
    final option = PollOption.fromJson(row);
    final pollId = row['poll_id'] as String;
    optionsByPoll.putIfAbsent(pollId, () => []).add(option);
  }

  return pollRows
      .map((row) => Poll.fromJson(row, optionsByPoll[row['id']] ?? []))
      .toList();
});
