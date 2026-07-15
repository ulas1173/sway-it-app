import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/profile.dart';

/// SharedPreferences'ta gecmis aramalarin saklandigi anahtar.
const _recentSearchesKey = 'recent_search_profiles';

/// Instagram'daki gibi: liste sonsuza kadar buyumesin diye en fazla bu kadar
/// kisi/profil gecmiste tutulur (en yeni basta).
const _maxRecentSearches = 15;

/// Arama sayfasinda tiklanan profilleri CIHAZDA YEREL olarak (SharedPreferences)
/// saklayan/yoneten repository - sunucuya hicbir sey yazilmaz, tamamen bu
/// cihaza/oturuma ozeldir.
class RecentSearchRepository {
  Future<List<Profile>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_recentSearchesKey) ?? [];
    return raw
        .map((s) => Profile.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
  }

  Future<void> _save(List<Profile> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _recentSearchesKey,
      profiles.map((p) => jsonEncode(p.toJson())).toList(),
    );
  }

  /// Bir profili gecmisin BASINA ekler. Zaten listede varsa once eski
  /// konumundan kaldirilir (ayni kisi iki kez gorunmez, en son aranan
  /// her zaman en ustte olur).
  Future<void> add(Profile profile) async {
    final current = await load();
    current.removeWhere((p) => p.id == profile.id);
    current.insert(0, profile);
    await _save(current.take(_maxRecentSearches).toList());
  }

  /// Kullanici bir gecmis arama ogesindeki çarpı (X) butonuna basinca
  /// SADECE o kisiyi listeden siler.
  Future<void> remove(String userId) async {
    final current = await load();
    current.removeWhere((p) => p.id == userId);
    await _save(current);
  }
}

final recentSearchRepositoryProvider =
    Provider<RecentSearchRepository>((ref) => RecentSearchRepository());

/// Gecmis aramalar listesini tutan, ekleme/silme islemlerini disariya
/// (arama sayfasina) sunan notifier. State degisince UI otomatik yenilenir.
class RecentSearchesNotifier extends AsyncNotifier<List<Profile>> {
  @override
  Future<List<Profile>> build() => ref.read(recentSearchRepositoryProvider).load();

  Future<void> addSearch(Profile profile) async {
    await ref.read(recentSearchRepositoryProvider).add(profile);
    state = AsyncValue.data(await ref.read(recentSearchRepositoryProvider).load());
  }

  Future<void> removeSearch(String userId) async {
    await ref.read(recentSearchRepositoryProvider).remove(userId);
    state = AsyncValue.data(await ref.read(recentSearchRepositoryProvider).load());
  }
}

final recentSearchesProvider =
    AsyncNotifierProvider<RecentSearchesNotifier, List<Profile>>(RecentSearchesNotifier.new);
