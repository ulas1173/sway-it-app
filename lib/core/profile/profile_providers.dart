import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../../models/profile.dart';
import 'profile_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) => ProfileRepository());

final usernameProvider = FutureProvider.family<String, String>((ref, userId) {
  return ref.watch(profileRepositoryProvider).getUsername(userId);
});

/// Kullanici adi + avatar bilgisini birlikte tutar. Üst bardaki profil
/// ikonu, Profil sayfasi ve Profili Duzenle sayfasi AYNI provider'i
/// izler; biri guncellendiginde `ref.invalidate(profileProvider(userId))`
/// cagrildiginda hepsi ayni anda tazelenir.
final profileProvider = FutureProvider.family<Profile, String>((ref, userId) {
  return ref.watch(profileRepositoryProvider).getProfile(userId);
});

final createdPollsProvider = FutureProvider.family<List<Poll>, String>((ref, userId) {
  return ref.watch(profileRepositoryProvider).getCreatedPolls(userId);
});

final favoritedPollsProvider = FutureProvider.family<List<Poll>, String>((ref, userId) {
  return ref.watch(profileRepositoryProvider).getFavoritedPolls(userId);
});

final voteHistoryProvider =
    FutureProvider.family<List<VoteHistoryEntry>, String>((ref, userId) {
  return ref.watch(profileRepositoryProvider).getVoteHistory(userId);
});

final pollResultsProvider =
    FutureProvider.autoDispose.family<Map<String, Map<String, dynamic>>, String>((ref, pollId) {
  return ref.watch(profileRepositoryProvider).getPollResults(pollId);
});
