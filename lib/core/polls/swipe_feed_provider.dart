import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../supabase/supabase_service.dart';
import 'favorite_repository.dart';

List<Poll> _parseSwipeFeedRows(
  List pollRows,
  List optionsRaw, {
  Map<String, String> usernamesById = const {},
  Set<String> favoritedIds = const {},
  // KRITIK DUZELTME: eskiden bu bilgi SADECE anketleri listeden HARIC
  // TUTMAK icin kullanilir, modele hic islenmezdi. Bu da su acigi
  // yaratiyordu: sunucu/istemci filtresi herhangi bir nedenle (zamanlama,
  // RLS kenar durumu) zaten oylanmis bir anketi disarida birakmayi
  // basaramazsa, kart sessizce "oylanmamis" gibi gorunuyordu (rozet
  // gorunmuyordu). Artik bu bilgi FILTRELEMEDEN BAGIMSIZ olarak HER anket
  // icin modele isleniyor - filtre basarisiz olsa bile UI dogru durumu
  // (rozet + sonuc cubuklari) gostermeye devam eder.
  Map<String, String> myVotesByPollId = const {},
}) {
  final optionsByPoll = <String, List<PollOption>>{};
  for (final row in optionsRaw.cast<Map<String, dynamic>>()) {
    final option = PollOption.fromJson(row);
    final pollId = row['poll_id'] as String;
    optionsByPoll.putIfAbsent(pollId, () => []).add(option);
  }

  return pollRows.cast<Map<String, dynamic>>().map((row) {
    final pollId = row['id'] as String;
    final votedOptionId = myVotesByPollId[pollId];
    return Poll.fromJson(
      row,
      optionsByPoll[pollId] ?? [],
      authorUsername: usernamesById[row['author_id']],
      isFavorited: favoritedIds.contains(pollId),
      isVoted: votedOptionId != null,
      votedOptionId: votedOptionId,
    );
  }).toList();
}

Future<Map<String, String>> fetchUsernames(List<String> authorIds) async {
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

/// fetchMyVotedPollIds ile ayni veriyi (poll_id -> option_id eslesmesi
/// olarak) doner. Kesfet/Takip gridinden zaten oylanmis bir ankete
/// dokunuldugunda, hangi secenegin secildigini vurgulamak icin gerekli.
Future<Map<String, String>> fetchMyVotesByPollId() async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return {};
  final rows = await supabase.from('votes').select('poll_id, option_id').eq('voter_id', userId);
  return {
    for (final r in (rows as List).cast<Map<String, dynamic>>())
      r['poll_id'] as String: r['option_id'] as String,
  };
}

/// Swipe (Tinder tarzi) besleme: get_swipe_feed() RPC'sinden anket id'lerini
/// alir, sonra bunlara ait secenekleri (poll_options) tek sorguda ceker.
/// autoDispose: kullanici bu ekrandan cikinca cache temizlenir, geri
/// donuldugunde taze bir feed cekilir.
final swipeFeedProvider = FutureProvider.autoDispose<List<Poll>>((ref) async {
  final pollsRaw = await supabase.rpc('get_swipe_feed', params: {'p_limit': 20});
  final myVotes = await fetchMyVotesByPollId();
  final pollRows = (pollsRaw as List)
      .cast<Map<String, dynamic>>()
      .where((p) => !myVotes.containsKey(p['id'] as String))
      .toList();

  if (pollRows.isEmpty) return [];

  final pollIds = pollRows.map((p) => p['id'] as String).toList();
  final authorIds = pollRows.map((p) => p['author_id'] as String).toSet().toList();
  final optionsRaw = await supabase.from('poll_options').select().inFilter('poll_id', pollIds);
  final usernamesById = await fetchUsernames(authorIds);
  // KRITIK DUZELTME: kalp butonunun ekrana ilk geldiginde dogru (dolu/bos)
  // durumda gorunmesi icin, kullanicinin favori id'leri feed ile BIRLIKTE
  // onceden cekilip her Poll'a isaretleniyor - artik sadece yerel/gecici
  // bir Set'e (UI state) guvenilmiyor.
  final favoritedIds = await FavoriteRepository().fetchMyFavoritedPollIds();

  return _parseSwipeFeedRows(
    pollRows,
    optionsRaw as List,
    usernamesById: usernamesById,
    favoritedIds: favoritedIds,
    myVotesByPollId: myVotes,
  ).where((p) => !p.isConcluded).toList();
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
  final myVotes = await fetchMyVotesByPollId();
  final pollRows = (pollsRaw as List)
      .cast<Map<String, dynamic>>()
      .where((p) => !myVotes.containsKey(p['id'] as String))
      .toList();

  final pollIds = pollRows.map((p) => p['id'] as String).toList();
  final authorIds = pollRows.map((p) => p['author_id'] as String).toSet().toList();
  final optionsRaw = pollIds.isEmpty
      ? const []
      : await supabase.from('poll_options').select().inFilter('poll_id', pollIds);
  final usernamesById = await fetchUsernames(authorIds);
  // KRITIK DUZELTME: favori durumu burada da onceden cekilip isaretlenir -
  // aksi halde Kesfet gridinden acilan bu kategori-modu swipe destesinde
  // kalp butonu her zaman "bos" gorunurdu (bkz. favori Supabase hatasi).
  final favoritedIds = await FavoriteRepository().fetchMyFavoritedPollIds();

  final polls = _parseSwipeFeedRows(
    pollRows,
    optionsRaw,
    usernamesById: usernamesById,
    favoritedIds: favoritedIds,
    myVotesByPollId: myVotes,
  ).where((p) => !p.isConcluded).toList();

  if (initialPollId == null) return polls;

  final index = polls.indexWhere((p) => p.id == initialPollId);
  if (index > 0) {
    final tapped = polls.removeAt(index);
    polls.insert(0, tapped);
    return polls;
  }
  if (index == 0) return polls;

  // KRITIK DUZELTME: get_swipe_feed() RPC'si, kullanicinin zaten oy verdigi
  // (veya kendi actigi) anketleri SUNUCU TARAFINDA tamamen disarida tutar -
  // bu yuzden tiklanan anket bu durumdaysa yukaridaki listede hic bulunmaz.
  // Onceden bu durumda sessizce "index > 0" kontrolu basarisiz oluyor ve
  // kullanici, tikladigi anket yerine listenin ilk anketiyle (rastgele
  // baska bir ankete atlamis gibi) karsilasiyordu. Simdi bu ankete DOGRUDAN
  // erisip, "sadece sonuc goster" modunda listenin basina ekliyoruz.
  final tappedPoll = await _fetchSinglePollWithVoteState(
    initialPollId,
    myVotes,
    favoritedIds: favoritedIds,
  );
  if (tappedPoll != null) {
    polls.insert(0, tappedPoll);
  }
  return polls;
}

/// Belirli bir anketi (kategori/oy filtresine bakmadan) dogrudan ceker ve
/// kullanicinin bu ankete daha once verdigi oyu (varsa) isaretler. Zaten
/// oylanmis ya da kullanicinin kendi actigi bir anket, get_swipe_feed()
/// tarafindan asla dondurulmedigi icin bu fallback gereklidir.
Future<Poll?> _fetchSinglePollWithVoteState(
  String pollId,
  Map<String, String> myVotes, {
  Set<String> favoritedIds = const {},
}) async {
  final pollRow =
      await supabase.from('polls').select().eq('id', pollId).maybeSingle();
  if (pollRow == null) return null;

  final optionsRaw = await supabase.from('poll_options').select().eq('poll_id', pollId);
  final authorId = pollRow['author_id'] as String;
  final usernamesById = await fetchUsernames([authorId]);
  final votedOptionId = myVotes[pollId];

  return Poll.fromJson(
    pollRow,
    (optionsRaw as List).cast<Map<String, dynamic>>().map(PollOption.fromJson).toList(),
    authorUsername: usernamesById[authorId],
    isVoted: votedOptionId != null,
    votedOptionId: votedOptionId,
    isFavorited: favoritedIds.contains(pollId),
  );
}
