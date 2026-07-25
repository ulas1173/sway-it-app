import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/poll.dart';
import '../../models/profile.dart';
import '../polls/hidden_poll_repository.dart';
import '../profile/block_repository.dart';
import '../supabase/supabase_service.dart';

/// Profil fotografi icin izin verilen uzantilar (avatars bucket'inin
/// allowed_mime_types kisitiyla ayni: jpg/jpeg/png/webp).
const _allowedAvatarExtensions = ['jpg', 'jpeg', 'png', 'webp'];

/// avatars bucket'i icin dosya boyutu siniri (bucket'ta da 5 MB olarak
/// tanimli - bkz. supabase/migrations/0002_storage_media.sql).
const _maxAvatarSizeBytes = 5 * 1024 * 1024;

/// Kullanici adi kurali: sadece harf, rakam, nokta ve alt cizgi, 3-24 karakter
/// (profiles tablosundaki check constraint'le ayni - bkz.
/// supabase/migrations/0004_fix_profiles_schema.sql).
final usernameRegExp = RegExp(r'^[a-zA-Z0-9_.]+$');

class ProfileUpdateException implements Exception {
  ProfileUpdateException(this.message);
  final String message;

  @override
  String toString() => message;
}

class VoteHistoryEntry {
  final Poll poll;
  final PollOption chosenOption;

  const VoteHistoryEntry({required this.poll, required this.chosenOption});
}

class ProfileRepository {
  Future<String> getUsername(String userId) async {
    final row =
        await supabase.from('profiles').select('username').eq('id', userId).single();
    return row['username'] as String;
  }

  /// Profili Duzenle sayfasi ve avatar gosterimleri icin kullanicinin
  /// kullanici adi + profil fotografi bilgisini tek seferde ceker.
  Future<Profile> getProfile(String userId) async {
    final row = await supabase
        .from('profiles')
        .select('id, username, avatar_url, hide_favorites')
        .eq('id', userId)
        .single();
    return Profile.fromJson(row);
  }

  /// Kullanici adini gunceller. Benzersizlik/format kontrolu UI tarafinda
  /// (is_username_taken RPC + regex) onceden yapilir; buradaki unique index
  /// veritabani seviyesinde son bir guvenlik agidir.
  Future<void> updateUsername(String userId, String newUsername) async {
    try {
      await supabase.from('profiles').update({'username': newUsername}).eq('id', userId);
    } catch (e) {
      final message = e.toString().toLowerCase();
      if (message.contains('profiles_username') || message.contains('username_lower_idx')) {
        throw ProfileUpdateException('Bu kullanıcı adı zaten kullanılıyor.');
      }
      rethrow;
    }
  }

  /// Kullanicinin favorilerini (Sway'lerini) diger kullanicilardan gizleyip
  /// gizlemeyecegini gunceller.
  Future<void> updateHideFavorites(String userId, bool hide) async {
    await supabase.from('profiles').update({'hide_favorites': hide}).eq('id', userId);
  }

  /// Secilen gorseli 'avatars' bucket'ina yukler, kullanicinin eski
  /// avatarlarini temizler ve profiles.avatar_url'i gunceller. Yeni (cache
  /// busting sorgu parametreli) URL'i doner.
  Future<String> updateAvatar(String userId, XFile file) async {
    final extension = _extensionFromFileName(file.name);
    if (!_allowedAvatarExtensions.contains(extension)) {
      throw ProfileUpdateException(
        'Desteklenmeyen dosya türü. Sadece JPG, JPEG, PNG veya WEBP yükleyebilirsin.',
      );
    }

    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length > _maxAvatarSizeBytes) {
      throw ProfileUpdateException('Dosya boyutu 5 MB\'ı aşamaz.');
    }

    // Onceki avatar(lar) farkli bir uzantiyla yuklenmis olabilir; klasorde
    // birikmesinler diye once temizliyoruz (best-effort, basarisiz olursa
    // yeni yuklemeyi engellemez).
    try {
      final existing = await supabase.storage.from('avatars').list(path: userId);
      if (existing.isNotEmpty) {
        await supabase.storage
            .from('avatars')
            .remove(existing.map((f) => '$userId/${f.name}').toList());
      }
    } catch (_) {
      // Temizlik basarisiz olsa da yuklemeye devam et.
    }

    final storagePath = '$userId/avatar.$extension';
    await supabase.storage.from('avatars').uploadBinary(
          storagePath,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );

    final publicUrl = supabase.storage.from('avatars').getPublicUrl(storagePath);
    // Ayni dosya adi tekrar yuklendiginde eski cache'lenmis gorselin aninda
    // degismesi icin cache-busting sorgu parametresi ekliyoruz.
    final cacheBustedUrl = '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';

    await supabase.from('profiles').update({'avatar_url': cacheBustedUrl}).eq('id', userId);

    return cacheBustedUrl;
  }

  String _extensionFromFileName(String fileName) {
    final parts = fileName.split('.');
    if (parts.length < 2) return '';
    return parts.last.toLowerCase();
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

  /// "Açılan Oylamalar" sekmesi: kullanicinin olusturdugu swayler.
  /// GUVENLIK / GIZLILIK: Baska bir kullanicinin profili goruntuleniyorsa
  /// anonim swayler (`is_anonymous == true`) veritabanindan HIC CEKILMEZ.
  /// Anonim swayleri sadece sahibi kendi profilinde gorebilir.
  Future<List<Poll>> getCreatedPolls(String userId) async {
    final currentUserId = supabase.auth.currentUser?.id;
    final isOwnProfile = currentUserId != null && currentUserId == userId;

    var query = supabase
        .from('polls')
        .select('*, poll_options(*)')
        .eq('author_id', userId);

    if (!isOwnProfile) {
      // Başkasının profiliyse anonim olanları GİZLE
      query = query.eq('is_anonymous', false);
    }

    final rows = await query.order('created_at', ascending: false);

    var polls = _parsePollsWithOptions(rows as List);
    
    final hiddenPollIds = await HiddenPollRepository().getHiddenPollIds();
    polls = polls.where((p) => !hiddenPollIds.contains(p.id)).toList();

    final myFavorites = await _fetchMyFavorites(userId, polls.map((p) => p.id).toList());
    return polls.map((p) => p.copyWithFavorited(myFavorites.contains(p.id))).toList();
  }

  /// "Favoriler" sekmesi: kullanicinin favorilerine ekledigi swayler.
  /// Bu swaylerden bazilarina kullanici ZATEN oy vermis olabilir (favorileme
  /// ve oylama birbirinden bagimsiz eylemlerdir) - bu yuzden donen Poll
  /// nesnelerine kullanicinin oyu (varsa) isVoted/votedOptionId olarak
  /// isleniyor. Boylece PollPreviewCard/PollResultBars, "Swaylediklerim"
  /// sekmesindeki AYNI mantikla dogru vurguyu ve "Swayledin" rozetini
  /// otomatik olarak gosterir - ayrica bir highlightOptionId aktarmaya
  /// gerek kalmaz.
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
    
    var polls = _parsePollsWithOptions(pollRows as List);
    final authorIds = polls.map((p) => p.authorId);
    final blockedAuthors = await BlockRepository().getBlockedAuthors(authorIds);
    final hiddenPollIds = await HiddenPollRepository().getHiddenPollIds();
    
    polls = polls.where((p) => !blockedAuthors.contains(p.authorId) && !hiddenPollIds.contains(p.id)).toList();
    
    // Veritabanindan gelen swayleri, poll_favorites tablosundaki siralama (pollIds)
    // ile ayni siraya (son favorilenen en uste) diziyoruz. IN sorgusu sirayi bozdugu icin.
    polls.sort((a, b) => pollIds.indexOf(a.id).compareTo(pollIds.indexOf(b.id)));

    final myVotes = await _fetchMyVotes(userId, pollIds);
    return polls.map((p) {
      final votedOptionId = myVotes[p.id];
      p = p.copyWithFavorited(true);
      return votedOptionId != null
          ? p.copyWithVote(isVoted: true, votedOptionId: votedOptionId)
          : p;
    }).toList();
  }

  /// Belirtilen kullanicinin, verilen sway id'lerine daha once verdigi
  /// oylari (poll_id -> option_id) doner. Oy vermedigi swayler haritada
  /// hic yer almaz.
  Future<Map<String, String>> _fetchMyVotes(String userId, List<String> pollIds) async {
    if (pollIds.isEmpty) return {};
    final rows = await supabase
        .from('votes')
        .select('poll_id, option_id')
        .eq('voter_id', userId)
        .inFilter('poll_id', pollIds);
    return {
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        r['poll_id'] as String: r['option_id'] as String,
    };
  }

  /// "Swaylediklerim" sekmesi: kullanicinin SONUCLANMIS swaylere verdigi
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

    var polls = _parsePollsWithOptions(pollRows as List);
    final authorIds = polls.map((p) => p.authorId);
    final blockedAuthors = await BlockRepository().getBlockedAuthors(authorIds);
    final hiddenPollIds = await HiddenPollRepository().getHiddenPollIds();
    
    polls = polls.where((p) => !blockedAuthors.contains(p.authorId) && !hiddenPollIds.contains(p.id)).toList();

    final myFavorites = await _fetchMyFavorites(userId, pollIds);
    final pollsById = {for (final p in polls) p.id: p};

    final entries = <VoteHistoryEntry>[];
    for (final row in rows) {
      final poll = pollsById[row['poll_id']];
      if (poll == null) continue; // aktif swayler dahil edildi

      PollOption? chosenOption;
      for (final o in poll.options) {
        if (o.id == row['option_id']) {
          chosenOption = o;
          break;
        }
      }
      if (chosenOption == null) continue;

      final pollWithFav = poll.copyWithFavorited(myFavorites.contains(poll.id));
      entries.add(VoteHistoryEntry(poll: pollWithFav, chosenOption: chosenOption));
    }
    return entries;
  }

  Future<Set<String>> _fetchMyFavorites(String userId, List<String> pollIds) async {
    if (pollIds.isEmpty) return {};
    final rows = await supabase
        .from('poll_favorites')
        .select('poll_id')
        .eq('user_id', userId)
        .inFilter('poll_id', pollIds);
    return (rows as List).map((r) => r['poll_id'] as String).toSet();
  }

  /// Bir swayin secenek bazli oy sayisi/yuzdesi (get_poll_results RPC'si).
  Future<Map<String, Map<String, dynamic>>> getPollResults(String pollId) async {
    final rows = await supabase.rpc('get_poll_results', params: {'p_poll_id': pollId});
    return {
      for (final r in (rows as List).cast<Map<String, dynamic>>()) r['option_id'] as String: r,
    };
  }
}
