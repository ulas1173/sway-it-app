import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase/supabase_service.dart';

/// Postgres'in "unique_violation" hata kodu (bkz. votes tablosundaki
/// uq_vote_per_poll (poll_id, voter_id) kisitlamasi - 0001_init_schema.sql).
const _uniqueViolationErrorCode = '23505';

class VoteRepository {
  /// Bir ankete oy verir. Ayni kullanicinin ayni ankete birden fazla oy
  /// vermesi HEM istemci HEM veritabani tarafinda engellenir:
  /// - Veritabani: votes.uq_vote_per_poll unique kisiti (poll_id, voter_id)
  ///   son savunma hattidir; iki eszamanli istek (ornegin ayni ankete iki
  ///   farkli cihazdan/istekten ayni anda oy verilmesi) olsa bile ikinci
  ///   satirin eklenmesine izin vermez.
  /// - Istemci: upsert + ignoreDuplicates ile normal akiste bu kisitla
  ///   catismak hata FIRLATMAZ, sessizce yok sayilir (boylece feed'de
  ///   yanlislikla tekrar gosterilen bir anket icin UI akisi bozulmaz).
  /// - Ek guvenlik agi: yukaridaki upsert her nedense (ag katmani, ileride
  ///   supabase-flutter davranis degisikligi vb.) ignoreDuplicates'i
  ///   atlayip unique_violation hatasi FIRLATIRSA, bunu da burada yakalayip
  ///   sessizce yutuyoruz - kullaniciya ham Postgres hatasi asla sizmaz ve
  ///   "zaten oy verilmis" durumu bir hata degil, beklenen bir sonuc olarak
  ///   ele alinir.
  Future<void> castVote({required String pollId, required String optionId}) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Oy vermek icin giris yapilmis olmali');
    }

    try {
      await supabase.from('votes').upsert(
        {
          'poll_id': pollId,
          'voter_id': userId,
          'option_id': optionId,
        },
        onConflict: 'poll_id,voter_id',
        ignoreDuplicates: true,
      );
    } on PostgrestException catch (e) {
      if (e.code != _uniqueViolationErrorCode) rethrow;
    }
  }

  /// Kullanicinin bu ankete verdigi oyu geri alir ("undo"). 0010 migration'i
  /// ile eklenen DELETE RLS politikasi sayesinde bu islem calisir; ilgili
  /// trigger de verilen +1 SwayCoin odulunu otomatik olarak geri alir.
  Future<void> undoVote({required String pollId}) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;

    await supabase.from('votes').delete().eq('poll_id', pollId).eq('voter_id', userId);
  }

  /// Kullanicinin bu ankete daha once verdigi oyun option_id'sini dondurur,
  /// hic oy vermediyse null doner.
  Future<String?> getMyVote(String pollId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final row = await supabase
        .from('votes')
        .select('option_id')
        .eq('poll_id', pollId)
        .eq('voter_id', userId)
        .maybeSingle();
    return row?['option_id'] as String?;
  }
}

final voteRepositoryProvider = Provider<VoteRepository>((ref) => VoteRepository());
