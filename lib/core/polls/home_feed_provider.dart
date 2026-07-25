import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../profile/block_repository.dart';
import '../supabase/supabase_service.dart';
import 'favorite_repository.dart';
import 'hidden_poll_repository.dart';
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
/// swayleri en yeniden eskiye siralar. Engellenen/engelleyen kullanicilarin
/// swayleri client-side filtreyle haric tutulur.
final homeFeedProvider = FutureProvider.family<List<Poll>, String?>((ref, categoryId) async {

  final List rawRows;
  if (categoryId == null) {
    rawRows = await supabase
        .from('polls')
        .select('*, poll_options(*)')
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .limit(50);
  } else {
    rawRows = await supabase
        .from('polls')
        .select('*, poll_options(*)')
        .eq('category_id', categoryId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .limit(50);
  }

  final allAuthorIds = rawRows.cast<Map<String, dynamic>>().map((p) => p['author_id'] as String);
  final blockedIds = await ref.read(blockRepositoryProvider).getBlockedAuthors(allAuthorIds);
  final hiddenPollIds = await ref.read(hiddenPollRepositoryProvider).getHiddenPollIds();

  // Engellenen/engelleyen kullanicilarin anketlerini ve gizlenen anketleri client-side haric tut
  final pollRows = rawRows
      .cast<Map<String, dynamic>>()
      .where((p) => !blockedIds.contains(p['author_id'] as String) && !hiddenPollIds.contains(p['id'] as String))
      .toList();

  final authorIds = pollRows.map((p) => p['author_id'] as String).toSet().toList();
  final usernamesById = await fetchUsernames(authorIds);

  return _parsePollsWithOptions(pollRows, usernamesById: usernamesById)
      .where((p) => !p.isConcluded)
      .toList();
});

/// "Takip Ettiklerim" sekmesi: sadece takip edilen kullanicilarin actigi
/// swayleri gosterir. Takip edilen kimse yoksa bos liste doner.
/// Zaten oylanan swayler ve engellenen kullanicilarin swayleri filtrelenir.
final followingFeedProvider = FutureProvider.autoDispose<List<Poll>>((ref) async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return [];

  // Takip edilen listesini cek
  final results = await supabase.from('follows').select('followed_id').eq('follower_id', userId);

  final followedIds = (results as List).map((r) => r['followed_id'] as String).toList();
  final blockedIds = await ref.read(blockRepositoryProvider).getBlockedAuthors(followedIds);

  // Engellenenler/engelleyenler takip listesinden de cikar
  final filteredFollowedIds =
      followedIds.where((id) => !blockedIds.contains(id)).toList();
  if (filteredFollowedIds.isEmpty) return [];

  final rows = await supabase
      .from('polls')
      .select('*, poll_options(*)')
      .inFilter('author_id', filteredFollowedIds)
      .isFilter('deleted_at', null)
      .order('created_at', ascending: false)
      .limit(50);

  final hiddenPollIds = await ref.read(hiddenPollRepositoryProvider).getHiddenPollIds();

  final pollRows = (rows as List)
      .cast<Map<String, dynamic>>()
      .where((p) => !hiddenPollIds.contains(p['id'] as String))
      .toList();
  final usernamesById = await fetchUsernames(filteredFollowedIds);

  final votedIds = await fetchMyVotedPollIds();
  final favoritedIds = await FavoriteRepository().fetchMyFavoritedPollIds();
  return _parsePollsWithOptions(pollRows, favoritedIds: favoritedIds, usernamesById: usernamesById)
      .where((p) => !votedIds.contains(p.id) && !p.isConcluded)
      .toList();
});
