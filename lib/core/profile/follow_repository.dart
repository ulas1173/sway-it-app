import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase/supabase_service.dart';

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

  Future<void> follow(String targetUserId) async {
    final userId = supabase.auth.currentUser!.id;
    await supabase.from('follows').insert({
      'follower_id': userId,
      'followed_id': targetUserId,
    });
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
}

final followRepositoryProvider = Provider<FollowRepository>((ref) => FollowRepository());
