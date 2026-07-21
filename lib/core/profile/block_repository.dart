import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/profile.dart';
import '../supabase/supabase_service.dart';

/// Postgres'in "unique_violation" hata kodu - blocks.blocks_pkey (blocker_id,
/// blocked_id) kisitlyla ayni - follow_repository.dart'taki ayni desen.
const _uniqueViolationErrorCode = '23505';

/// Engellenenler listesi icin sayfa boyutu (lazy loading) - FollowListPage ile ayni.
const blockListPageSize = 30;

class BlockRepository {
  /// [userId] kullanicinizi engelliyor musunuz? (tek yön: sen → o)
  Future<bool> isBlocked(String userId) async {
    final me = supabase.auth.currentUser?.id;
    if (me == null || me == userId) return false;

    final row = await supabase
        .from('blocks')
        .select()
        .eq('blocker_id', me)
        .eq('blocked_id', userId)
        .maybeSingle();
    return row != null;
  }

  /// Herhangi bir yonde (sen → o VEYA o → sen) engel var mi?
  /// Supabase RPC fonksiyonu is_blocked_either_way'i cagirır.
  Future<bool> isBlockedEitherWay(String userId) async {
    final me = supabase.auth.currentUser?.id;
    if (me == null || me == userId) return false;

    final result = await supabase.rpc(
      'is_blocked_either_way',
      params: {'other_user_id': userId},
    );
    return result as bool? ?? false;
  }

  /// Verilen yazar ID'leri listesindeki her bir kullanici icin `isBlockedEitherWay` 
  /// (hem bizim engelledigimiz hem de bizi engelleyen) kontrolu yapar ve 
  /// aralarinda herhangi bir engel bulunan yazar ID'lerini dondurur.
  /// Not: RLS bizi engelleyenleri toplu cekmeye izin vermedigi icin,
  /// bu sekilde author bazinda SECURITY DEFINER olan RPC cagirilarak yapilmalidir.
  Future<Set<String>> getBlockedAuthors(Iterable<String> authorIds) async {
    final uniqueIds = authorIds.toSet().toList();
    if (uniqueIds.isEmpty) return {};

    final blockStatuses = await Future.wait(
      uniqueIds.map((id) => isBlockedEitherWay(id))
    );

    final blockedAuthors = <String>{};
    for (int i = 0; i < uniqueIds.length; i++) {
      if (blockStatuses[i]) {
        blockedAuthors.add(uniqueIds[i]);
      }
    }
    return blockedAuthors;
  }

  /// [userId]'yi engelle. Zaten engelleniyorsa sessizce yok say
  /// (follow_repository.dart + vote_repository.dart'taki cift katmanli
  /// guvenlik deseniyle ayni yaklasim).
  Future<void> block(String userId) async {
    final me = supabase.auth.currentUser!.id;
    if (me == userId) return;

    try {
      await supabase.from('blocks').upsert(
        {'blocker_id': me, 'blocked_id': userId},
        onConflict: 'blocker_id,blocked_id',
        ignoreDuplicates: true,
      );
    } on PostgrestException catch (e) {
      if (e.code != _uniqueViolationErrorCode) rethrow;
    }
  }

  /// [userId] uzerindeki engeli kaldir.
  Future<void> unblock(String userId) async {
    final me = supabase.auth.currentUser!.id;
    await supabase
        .from('blocks')
        .delete()
        .eq('blocker_id', me)
        .eq('blocked_id', userId);
  }

  /// Engellenen kullanicilarin profillerini SAYFALI (lazy loading) sekilde
  /// dondurur - FollowRepository.getFollowers ile ayni sayfalama deseni.
  Future<List<Profile>> getBlockedUsers({
    int offset = 0,
    int limit = blockListPageSize,
  }) async {
    final me = supabase.auth.currentUser?.id;
    if (me == null) return [];

    final rows = await supabase
        .from('blocks')
        .select('blocked_id')
        .eq('blocker_id', me)
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    final ids = (rows as List).map((r) => r['blocked_id'] as String).toList();
    if (ids.isEmpty) return [];

    final profileRows = await supabase
        .from('profiles')
        .select('id, username, avatar_url')
        .inFilter('id', ids);

    final byId = {
      for (final r in (profileRows as List).cast<Map<String, dynamic>>())
        r['id'] as String: Profile.fromJson(r),
    };
    // Blok tablosundaki siraya (en yeni engelleme oncelikli) sadik kal
    return ids.map((id) => byId[id]).whereType<Profile>().toList();
  }
}

final blockRepositoryProvider =
    Provider<BlockRepository>((ref) => BlockRepository());
