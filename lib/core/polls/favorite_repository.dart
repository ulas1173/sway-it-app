import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase/supabase_service.dart';

class FavoriteRepository {
  Future<void> addFavorite(String pollId) async {
    final userId = supabase.auth.currentUser!.id;
    await supabase.from('poll_favorites').insert({'user_id': userId, 'poll_id': pollId});
  }

  Future<void> removeFavorite(String pollId) async {
    final userId = supabase.auth.currentUser!.id;
    await supabase.from('poll_favorites').delete().eq('user_id', userId).eq('poll_id', pollId);
  }
}

final favoriteRepositoryProvider = Provider<FavoriteRepository>((ref) => FavoriteRepository());
