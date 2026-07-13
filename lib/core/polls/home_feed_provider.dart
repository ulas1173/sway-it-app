import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/poll.dart';
import '../supabase/supabase_service.dart';

/// Anasayfa kesif grid'i icin: verilen kategoriye (null ise "Tumu") ait
/// anketleri en yeniden eskiye siralar. Swipe feed'in aksine burada rastgele
/// siralama veya "kendi anketini/oyladigini gizleme" kurali yok - bu tamamen
/// gozatma/kesif amacli, herkese ayni sirada gorunen bir liste.
final homeFeedProvider = FutureProvider.family<List<Poll>, String?>((ref, categoryId) async {
  final rows = categoryId == null
      ? await supabase
          .from('polls')
          .select('*, poll_options(*)')
          .order('created_at', ascending: false)
          .limit(50)
      : await supabase
          .from('polls')
          .select('*, poll_options(*)')
          .eq('category_id', categoryId)
          .order('created_at', ascending: false)
          .limit(50);

  return (rows as List).cast<Map<String, dynamic>>().map((row) {
    final optionsRaw = (row['poll_options'] as List?) ?? [];
    final options =
        optionsRaw.cast<Map<String, dynamic>>().map((o) => PollOption.fromJson(o)).toList();
    return Poll.fromJson(row, options);
  }).toList();
});
