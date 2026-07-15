import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../supabase/supabase_service.dart';
import 'favorite_repository.dart';
import 'swipe_feed_provider.dart';

List<Poll> _parsePollsWithOptions(
  List rows, {
  Set<String> favoritedIds = const {},
  Map<String, String> usernamesById = const {},
}) {
  return rows.cast<Map<String, dynamic>>().map((row) {
    final optionsRaw = (row['poll_options'] as List?) ?? [];
    final options =
        optionsRaw.cast<Map<String, dynamic>>().map((o) => PollOption.fromJson(o)).toList();
    return Poll.fromJson(
      row,
      options,
      isFavorited: favoritedIds.contains(row['id']),
      authorUsername: usernamesById[row['author_id']],
    );
  }).toList();
}

/// Anasayfa kesif grid'i icin: verilen kategoriye (null ise "Tumu") ait
/// anketleri en yeniden eskiye siralar. Swipe feed'in aksine burada rastgele
/// siralama veya "kendi anketini/oyladigini gizleme" kurali yok - bu tamamen
/// gozatma/kesif amacli, herkese ayni sirada gorunen bir liste.
final homeFeedProvider = FutureProvider.family<List<Poll>, String?>((ref, categoryId) async {
  final rows = categoryId == null
      ? await supabase
          .from('polls')
          .select('*, poll_options(*)')
          .order('created_at', ascending: false)
          .limit(50)
      : await supabase
          .from('polls')
          .select('*, poll_options(*)')
          .eq('category_id', categoryId)
          .order('created_at', ascending: false)
          .limit(50);

  final pollRows = (rows as List).cast<Map<String, dynamic>>();
  final authorIds = pollRows.map((p) => p['author_id'] as String).toSet().toList();
  final usernamesById = await fetchUsernames(authorIds);

  return _parsePollsWithOptions(pollRows, usernamesById: usernamesById);
});

/// "Takip Ettiklerim" sekmesi: sadece takip edilen kullanicilarin actigi
/// anketleri gosterir. Takip edilen kimse yoksa bos liste doner.
/// Zaten oylanan anketler swipe destesine tekrar girmesin diye filtrelenir.
final followingFeedProvider = FutureProvider.autoDispose<List<Poll>>((ref) async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return [];

  final followedRows = await supabase.from('follows').select('followed_id').eq('follower_id', userId);
  final followedIds = (followedRows as List).map((r) => r['followed_id'] as String).toList();
  if (followedIds.isEmpty) return [];

  final rows = await supabase
      .from('polls')
      .select('*, poll_options(*)')
      .inFilter('author_id', followedIds)
      .order('created_at', ascending: false)
      .limit(50);

  final pollRows = (rows as List).cast<Map<String, dynamic>>();
  final usernamesById = await fetchUsernames(followedIds);

  final votedIds = await fetchMyVotedPollIds();
  final favoritedIds = await FavoriteRepository().fetchMyFavoritedPollIds();
  return _parsePollsWithOptions(pollRows, favoritedIds: favoritedIds, usernamesById: usernamesById)
      .where((p) => !votedIds.contains(p.id) && !p.isConcluded)
      .toList();
});
