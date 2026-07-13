import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/category.dart';
import '../supabase/supabase_service.dart';

/// Sabit kategori listesini (Giyim, Elektronik, vb.) çeker.
/// Kategoriler çok sık değişmediği için basit bir FutureProvider yeterli.
final categoriesProvider = FutureProvider<List<AppCategory>>((ref) async {
  final response = await supabase.from('categories').select().order('name');
  return (response as List)
      .map((row) => AppCategory.fromJson(row as Map<String, dynamic>))
      .toList();
});
