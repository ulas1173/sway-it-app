import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase/supabase_service.dart';

/// Postgres'in "unique_violation" hata kodu (bkz. poll_favorites_pkey
/// (user_id, poll_id) kisitlamasi - 0007_poll_lifecycle_and_visibility.sql).
/// Ayni desen vote_repository.dart / follow_repository.dart'ta da kullanilir.
const _uniqueViolationErrorCode = '23505';

class FavoriteRepository {
  /// Bu kullanicinin favorilerine ekledigi TUM anket id'lerini dondurur.
  /// Kart olusturulurken (swipe/kesif feed'lerinde) her anketin
  /// isFavorited alanini DOGRU baslatmak icin kullanilir - boylece kalp
  /// butonu ekrana ilk geldiginde zaten dolu gorunmesi gereken anketlerde
  /// bos gorunmez.
  Future<Set<String>> fetchMyFavoritedPollIds() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return {};
    final rows = await supabase.from('poll_favorites').select('poll_id').eq('user_id', userId);
    return (rows as List).map((r) => r['poll_id'] as String).toSet();
  }

  /// Bu kullanicinin bu ankete daha once favori eklediyse true doner.
  Future<bool> isFavorited(String pollId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return false;
    final row = await supabase
        .from('poll_favorites')
        .select('poll_id')
        .eq('user_id', userId)
        .eq('poll_id', pollId)
        .maybeSingle();
    return row != null;
  }

  Future<void> addFavorite(String pollId) async {
    final userId = supabase.auth.currentUser!.id;
    try {
      await supabase.from('poll_favorites').insert({'user_id': userId, 'poll_id': pollId});
    } on PostgrestException catch (e) {
      // KRITIK DUZELTME: kullanici zaten favoriye almis bir ankete tekrar
      // dokunursa (ornegin UI onceden yanlis "bos" gosterdiyse, ya da ayni
      // istek iki kez tetiklendiyse) INSERT, poll_favorites_pkey (user_id,
      // poll_id) unique kisitiyla catisir. Bu durum bir hata degil, "zaten
      // favoride" anlamina geldigi icin burada sessizce yutuluyor - kullanici
      // asla ham Postgres hatasi gormez.
      if (e.code != _uniqueViolationErrorCode) rethrow;
    }
  }

  Future<void> removeFavorite(String pollId) async {
    final userId = supabase.auth.currentUser!.id;
    await supabase.from('poll_favorites').delete().eq('user_id', userId).eq('poll_id', pollId);
  }

  /// Favori durumunu GUVENLI sekilde tersine cevirir: once veritabaninda bu
  /// kayit gercekten var mi diye BAKAR, sonucuna gore DELETE ya da INSERT
  /// yapar - yerel/varsayilan bir UI durumuna guvenip kor kor INSERT
  /// denemez. Bu sayede "zaten favoride olan bir anketi tekrar
  /// favorilemeye calisma" senaryosunda duplicate key hatasi ASLA olusmaz.
  /// Doner deger: islem sonrasi GUNCEL favori durumu (true = artik favoride).
  Future<bool> toggleFavorite(String pollId) async {
    final alreadyFavorited = await isFavorited(pollId);
    try {
      if (alreadyFavorited) {
        await removeFavorite(pollId);
        return false;
      } else {
        await addFavorite(pollId);
        return true;
      }
    } on PostgrestException {
      // Ag/gecikme kaynakli bir yaris durumunda (iki dokunma ust uste
      // geldiyse) son durumu veritabanindan tekrar okuyup dogru degeri
      // donuyoruz - kullaniciya kirmizi hata ekrani ASLA gösterilmez,
      // cagiran taraf (UI) burada firlatilmayan bir sonuçla devam eder.
      return isFavorited(pollId);
    }
  }
}

final favoriteRepositoryProvider = Provider<FavoriteRepository>((ref) => FavoriteRepository());
