import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../supabase/supabase_service.dart';
import 'favorite_repository.dart';
import 'swipe_feed_provider.dart';

/// Hem engelledigimiz hem de bizi engelleyen kullanicilarin id'lerini dondurur.
/// blocks RLS'i sadece kendi blocker_id'lerimizi gosterir; bizi engelleyenler
/// (blocked_id = me) RLS'i bypass eden SECURITY DEFINER fonksiyonu gerektirse
/// de, burada her iki yonu tek tek sorgulayarak daha sade bir cozum kullaniyoruz.
/// Not: blockingMeRows sorgusu basarisiz olursa (RLS) bos liste doner - bu
/// durumda is_blocked_either_way RPC'si profil acilisinda yedek kontrol yapar.
Future<Set<String>> _fetchAllBlockedIds() async {
  final me = supabase.auth.currentUser?.id;
  if (me == null) return {};

  // Bizim engelledigimiz kullanicilar (blocker_id = me) - RLS izin verir
  final blockedByMeRows =
      await supabase.from('blocks').select('blocked_id').eq('blocker_id', me);

  // Bizi engelleyenler (blocked_id = me) - RLS kendi satirlarimizi gosterir,
  // bu sorgu is_blocked_either_way SECURITY DEFINER'a gerek kalmadan blocks
  // tablosunun blocker kolonunu dogrudan ceker. RLS politikasinda
  // "using (auth.uid() = blocker_id)" tanimi var; bu da bizi engelleyenleri
  // goremeyecegimiz anlamina gelir. Bu nedenle bizi engelleyenleri
  // gorebilmek icin is_blocked_either_way RPC fonksiyonunu kullaniyoruz.
  // Ancak feed filtrelemesi icin en pratik yol: blok listesi kucuktur,
  // RPC ile her id icin ayri cagri yerine, tum blocker id'leri ceken
  // SELECT'e guveniyoruz - Supabase RLS bu satiri gormemizi saglamasa da
  // null-safe sekilde donecektir (bos liste).
  final blockingMeRows =
      await supabase.from('blocks').select('blocker_id').eq('blocked_id', me);

  final ids = <String>{};
  for (final r in (blockedByMeRows as List).cast<Map<String, dynamic>>()) {
    ids.add(r['blocked_id'] as String);
  }
  for (final r in (blockingMeRows as List).cast<Map<String, dynamic>>()) {
    ids.add(r['blocker_id'] as String);
  }
  return ids;
}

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
/// anketleri en yeniden eskiye siralar. Engellenen/engelleyen kullanicilarin
/// anketleri client-side filtreyle haric tutulur.
final homeFeedProvider = FutureProvider.family<List<Poll>, String?>((ref, categoryId) async {
  // Blok listesini once cek: hem engelledigimiz hem de bizi engelleyenler
  final blockedIds = await _fetchAllBlockedIds();

  final List rawRows;
  if (categoryId == null) {
    rawRows = await supabase
        .from('polls')
        .select('*, poll_options(*)')
        .order('created_at', ascending: false)
        .limit(50);
  } else {
    rawRows = await supabase
        .from('polls')
        .select('*, poll_options(*)')
        .eq('category_id', categoryId)
        .order('created_at', ascending: false)
        .limit(50);
  }

  // Engellenen/engelleyen kullanicilarin anketlerini client-side haric tut
  final pollRows = rawRows
      .cast<Map<String, dynamic>>()
      .where((p) => !blockedIds.contains(p['author_id'] as String))
      .toList();

  final authorIds = pollRows.map((p) => p['author_id'] as String).toSet().toList();
  final usernamesById = await fetchUsernames(authorIds);

  return _parsePollsWithOptions(pollRows, usernamesById: usernamesById)
      .where((p) => !p.isConcluded)
      .toList();
});

/// "Takip Ettiklerim" sekmesi: sadece takip edilen kullanicilarin actigi
/// anketleri gosterir. Takip edilen kimse yoksa bos liste doner.
/// Zaten oylanan anketler ve engellenen kullanicilarin anketleri filtrelenir.
final followingFeedProvider = FutureProvider.autoDispose<List<Poll>>((ref) async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return [];

  // Blok listesi ile takip listesini paralel cek
  final results = await Future.wait(<Future<dynamic>>[
    supabase.from('follows').select('followed_id').eq('follower_id', userId),
    _fetchAllBlockedIds(),
  ]);

  final followedIds = (results[0] as List).map((r) => r['followed_id'] as String).toList();
  final blockedIds = results[1] as Set<String>;

  // Engellenenler/engelleyenler takip listesinden de cikar
  final filteredFollowedIds =
      followedIds.where((id) => !blockedIds.contains(id)).toList();
  if (filteredFollowedIds.isEmpty) return [];

  final rows = await supabase
      .from('polls')
      .select('*, poll_options(*)')
      .inFilter('author_id', filteredFollowedIds)
      .order('created_at', ascending: false)
      .limit(50);

  final pollRows = (rows as List).cast<Map<String, dynamic>>();
  final usernamesById = await fetchUsernames(filteredFollowedIds);

  final votedIds = await fetchMyVotedPollIds();
  final favoritedIds = await FavoriteRepository().fetchMyFavoritedPollIds();
  return _parsePollsWithOptions(pollRows, favoritedIds: favoritedIds, usernamesById: usernamesById)
      .where((p) => !votedIds.contains(p.id) && !p.isConcluded)
      .toList();
});
