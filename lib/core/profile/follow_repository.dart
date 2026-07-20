import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/profile.dart';
import '../supabase/supabase_service.dart';

/// Postgres'in "unique_violation" hata kodu - follows.follows_pkey (follower_id,
/// followed_id) kisitiyla ayni (bkz. vote_repository.dart'taki ayni desen).
const _uniqueViolationErrorCode = '23505';

/// Takipci/takip edilen listeleri icin sayfa boyutu (lazy loading).
const followListPageSize = 30;

class FollowRepository {
  Future<bool> isFollowing(String targetUserId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null || userId == targetUserId) return false;

    final row = await supabase
        .from('follows')
        .select()
        .eq('follower_id', userId)
        .eq('followed_id', targetUserId)
        .maybeSingle();
    return row != null;
  }

  /// Bir kullaniciyi takip eder. Ayni kullaniciyi iki kez takip etmek HEM
  /// istemci HEM veritabani tarafinda engellenir:
  /// - Veritabani: follows.follows_pkey (follower_id, followed_id) kisiti
  ///   son savunma hattidir (bkz. 0010_follows_undo_and_vote_rewards.sql).
  /// - Istemci: upsert + ignoreDuplicates ile normal akiste bu kisitla
  ///   catismak hata FIRLATMAZ, sessizce yok sayilir (castVote'taki ayni
  ///   cift katmanli guvence deseni - bkz. vote_repository.dart).
  Future<void> follow(String targetUserId) async {
    final userId = supabase.auth.currentUser!.id;
    if (userId == targetUserId) return; // kendini takip etmek anlamsiz

    try {
      await supabase.from('follows').upsert(
        {'follower_id': userId, 'followed_id': targetUserId},
        onConflict: 'follower_id,followed_id',
        ignoreDuplicates: true,
      );
    } on PostgrestException catch (e) {
      if (e.code != _uniqueViolationErrorCode) rethrow;
    }
  }

  Future<void> unfollow(String targetUserId) async {
    final userId = supabase.auth.currentUser!.id;
    await supabase
        .from('follows')
        .delete()
        .eq('follower_id', userId)
        .eq('followed_id', targetUserId);
  }

  /// Bu kullanicinin takip ettigi herkesin id'lerini dondurur.
  Future<List<String>> getFollowedIds(String userId) async {
    final rows = await supabase.from('follows').select('followed_id').eq('follower_id', userId);
    return (rows as List).map((r) => r['followed_id'] as String).toList();
  }

  /// Profilleri, verilen id sirasina (en son takip edilenden en eskiye) sadik
  /// kalarak ceker - takipci/takip edilen listelerinde tutarli bir sira icin.
  Future<List<Profile>> _fetchProfilesInOrder(List<String> ids) async {
    if (ids.isEmpty) return [];
    final rows =
        await supabase.from('profiles').select('id, username, avatar_url').inFilter('id', ids);
    final byId = {
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        r['id'] as String: Profile.fromJson(r),
    };
    return ids.map((id) => byId[id]).whereType<Profile>().toList();
  }

  /// Bir kullanicinin takipcilerini SAYFALI (lazy loading) sekilde dondurur -
  /// cok fazla takipcisi olan kullanicilarda da tum liste tek seferde
  /// cekilmez, kaydirma ilerledikce yeni sayfalar istenir.
  Future<List<Profile>> getFollowers(String userId,
      {int offset = 0, int limit = followListPageSize, String? searchQuery}) async {
    var query = supabase
        .from('follows')
        .select('follower_id, profiles!follows_follower_id_fkey!inner(id, username, avatar_url)')
        .eq('followed_id', userId);

    if (searchQuery != null && searchQuery.isNotEmpty) {
      query = query.ilike('profiles.username', '%$searchQuery%');
    }

    final rows = await query
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    return (rows as List).map((r) => Profile.fromJson(r['profiles'] as Map<String, dynamic>)).toList();
  }

  /// getFollowers ile ayni sayfalama mantigi, bu sefer takip edilenler icin.
  Future<List<Profile>> getFollowing(String userId,
      {int offset = 0, int limit = followListPageSize, String? searchQuery}) async {
    var query = supabase
        .from('follows')
        .select('followed_id, profiles!follows_followed_id_fkey!inner(id, username, avatar_url)')
        .eq('follower_id', userId);

    if (searchQuery != null && searchQuery.isNotEmpty) {
      query = query.ilike('profiles.username', '%$searchQuery%');
    }

    final rows = await query
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    return (rows as List).map((r) => Profile.fromJson(r['profiles'] as Map<String, dynamic>)).toList();
  }
}

final followRepositoryProvider = Provider<FollowRepository>((ref) => FollowRepository());

/// Takipci sayisini canli (realtime) izler - CoinBalanceChip'in
/// walletBalanceProvider'la yaptigi ayni desen (bkz. wallet_providers.dart):
/// follows tablosu 0012 migration'i ile supabase_realtime yayinina eklendi,
/// bu sayede sayim polling YAPMADAN websocket uzerinden guncel kalir.
final followersCountProvider = StreamProvider.family<int, String>((ref, userId) {
  return supabase
      .from('follows')
      .stream(primaryKey: ['follower_id', 'followed_id'])
      .eq('followed_id', userId)
      .map((rows) => rows.length);
});

/// Takip edilen sayisini ayni sekilde canli izler.
final followingCountProvider = StreamProvider.family<int, String>((ref, userId) {
  return supabase
      .from('follows')
      .stream(primaryKey: ['follower_id', 'followed_id'])
      .eq('follower_id', userId)
      .map((rows) => rows.length);
});
