import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../../models/profile.dart';
import '../supabase/supabase_service.dart';

/// Bir aramanin dondurdugu sonuc sayisi ustunde bir sinir - Kesfet aramasi
/// "sonsuz kaydirma" gerektirmeyen, hizli/anlik bir on-izleme niteliginde
/// oldugu icin (tipki home_feed/swipe feed'lerdeki .limit(50) deseni gibi).
const _searchResultLimit = 30;

/// Kesfet sayfasindaki arama alani icin: hem kullanicilari (username ILIKE)
/// hem de anketleri (question ILIKE) tarar. İki sonuc kumesi ayri tutulur
/// (UI'da sekmelerle ayristirmak icin) - tek bir SQL sorgusunda birlestirmek
/// sonuclarin turunu (kullanici/anket) belirsizlestirir.
class SearchRepository {
  Future<List<Profile>> searchUsers(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final rows = await supabase
        .from('profiles')
        .select('id, username, avatar_url')
        .ilike('username', '%$trimmed%')
        .order('username')
        .limit(_searchResultLimit);
    return (rows as List)
        .cast<Map<String, dynamic>>()
        .map(Profile.fromJson)
        .toList();
  }

  Future<List<Poll>> searchPolls(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final rows = await supabase
        .from('polls')
        .select('*, poll_options(*)')
        .ilike('question', '%$trimmed%')
        .order('created_at', ascending: false)
        .limit(_searchResultLimit);
    return rows.cast<Map<String, dynamic>>().map((row) {
      final optionsRaw = (row['poll_options'] as List?) ?? [];
      final options =
          optionsRaw.cast<Map<String, dynamic>>().map((o) => PollOption.fromJson(o)).toList();
      return Poll.fromJson(row, options);
    }).toList();
  }
}

final searchRepositoryProvider = Provider<SearchRepository>((ref) => SearchRepository());

/// Arama kutusunun anlik metnini tutar; sayfa arama moduna girip cikinca
/// (ya da metin temizlenince) sifirlanir. Debounce mantigi UI (arama alani)
/// tarafinda uygulanir - burasi sadece son onaylanmis sorguyu tutar.
final searchQueryProvider = StateProvider<String>((ref) => '');

final userSearchResultsProvider = FutureProvider.autoDispose<List<Profile>>((ref) {
  final query = ref.watch(searchQueryProvider);
  return ref.watch(searchRepositoryProvider).searchUsers(query);
});

final pollSearchResultsProvider = FutureProvider.autoDispose<List<Poll>>((ref) {
  final query = ref.watch(searchQueryProvider);
  return ref.watch(searchRepositoryProvider).searchPolls(query);
});
