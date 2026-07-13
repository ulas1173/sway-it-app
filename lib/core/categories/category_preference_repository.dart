import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase/supabase_service.dart';

class CategoryPreferenceRepository {
  Future<Set<String>> getPreferences(String userId) async {
    final rows = await supabase
        .from('user_category_preferences')
        .select('category_id')
        .eq('user_id', userId);
    return (rows as List).map((r) => r['category_id'] as String).toSet();
  }

  /// Mevcut tum tercihleri silip, secilenleri yeniden yazar (tam degistirme).
  Future<void> setPreferences(String userId, Set<String> categoryIds) async {
    await supabase.from('user_category_preferences').delete().eq('user_id', userId);
    if (categoryIds.isEmpty) return;

    await supabase.from('user_category_preferences').insert([
      for (final categoryId in categoryIds) {'user_id': userId, 'category_id': categoryId},
    ]);
  }
}

final categoryPreferenceRepositoryProvider =
    Provider<CategoryPreferenceRepository>((ref) => CategoryPreferenceRepository());
