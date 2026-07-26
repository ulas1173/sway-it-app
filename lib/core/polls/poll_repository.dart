import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../media/image_service.dart';
import '../supabase/supabase_service.dart';

class PollRepository {
  final SupabaseClient _client = supabase;

  /// Yeni bir sway olusturur: once polls satirini ekler, sonra her secenek
  /// icin gorseli 'poll-media' bucket'ina yukleyip poll_options satirini ekler.
  ///
  /// [optionImages]: key = option_key ('A'/'B' ya da 'YES'), value = secilen gorsel.
  /// [optionLabels]: opsiyonel, key = option_key, value = secenegin metin etiketi.
  Future<void> createPoll({
    required String pollType, // 'ab' | 'single'
    required String question,
    required String categoryId,
    required bool isAnonymous,
    required Map<String, XFile> optionImages,
    Map<String, String>? optionLabels,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sway olusturmak icin giris yapilmis olmali');
    }

    final pollRow = await _client
        .from('polls')
        .insert({
          'author_id': userId,
          'poll_type': pollType,
          'question': question,
          'category_id': categoryId,
          'is_anonymous': isAnonymous,
        })
        .select()
        .single();

    final pollId = pollRow['id'] as String;

    // KRITIK DUZELTME: secenek gorselleri yuklenirken (ag hatasi, dosya cok
    // buyuk vb.) herhangi bir adim basarisiz olursa, az once eklenen polls
    // satiri "hayalet" (secenek(ler)i eksik) sekilde veritabaninda kalirdi -
    // bu da feed sorgularinda (get_swipe_feed, homeFeedProvider) seceneksiz/
    // yarim bir swayin gorunmesine yol acabilirdi. Simdi herhangi bir adim
    // basarisiz olursa, olusturulan polls satirini geri siliyoruz (best-effort
    // rollback) ve orijinal hatayi tekrar firlatiyoruz.
    try {
      if (pollType == 'single') {
        // Tekli swayde tek gorsel var, ama votes.option_id bir poll_option
        // satirina referans vermek zorunda. Bu yuzden hem YES hem NO satirini
        // AYNI gorselle olusturuyoruz - kullaniciya gorsel bir kez sorulur,
        // ama "evet" ya da "hayir" oyunun referans verecegi bir satir her
        // zaman hazir olur.
        final file = optionImages['YES']!;
        final imageUrl = await _uploadOptionImage(userId, pollId, 'single', file);

        await _client.from('poll_options').insert([
          {
            'poll_id': pollId,
            'option_key': 'YES',
            'label': optionLabels?['YES'],
            'image_url': imageUrl,
          },
          {
            'poll_id': pollId,
            'option_key': 'NO',
            'label': optionLabels?['NO'],
            'image_url': imageUrl,
          },
        ]);
        return;
      }

      for (final entry in optionImages.entries) {
        final optionKey = entry.key;
        final imageUrl = await _uploadOptionImage(userId, pollId, optionKey, entry.value);

        await _client.from('poll_options').insert({
          'poll_id': pollId,
          'option_key': optionKey,
          'label': optionLabels?[optionKey],
          'image_url': imageUrl,
        });
      }
    } catch (e) {
      await _rollbackPoll(pollId);
      rethrow;
    }
  }

  /// createPoll() sirasinda gorsel yukleme/secenek ekleme adimlarindan biri
  /// basarisiz olursa cagrilir. polls satirini silmek, `on delete cascade`
  /// sayesinde o ana kadar eklenmis olabilecek poll_options satirlarini da
  /// otomatik temizler. Bu best-effort bir temizliktir: silme islemi de
  /// basarisiz olursa (ornegin ag baglantisi tamamen kesildiyse) sessizce
  /// yutulur - kullaniciya asil (orijinal) hata gosterilmesi daha onemlidir.
  Future<void> _rollbackPoll(String pollId) async {
    try {
      await _client.from('polls').delete().eq('id', pollId);
    } catch (_) {
      // Best-effort: temizlik basarisiz olsa da orijinal hata kullaniciya
      // dogru sekilde iletilsin diye burada yeni bir hata firlatilmiyor.
    }
  }

  /// Bir swayi soft-delete ile siler. Dogrudan .update() kullanmak PostgreSQL
  /// RLS'in WITH CHECK mekanizmasina takiliyor (SELECT politikasindaki
  /// `deleted_at IS NULL` kosulu, UPDATE sonrasi yeni satira da uygulanir).
  /// Bu nedenle SECURITY DEFINER tanimli soft_delete_poll RPC'si kullanilir:
  /// fonksiyon RLS'i dahili yetki kontroluyle (author_id = auth.uid()) bypass
  /// eder ve satiri guvenle gunceller.
  Future<void> deletePoll(String pollId) async {
    await _client.rpc('soft_delete_poll', params: {'p_poll_id': pollId});
  }


  /// Bir seçeneğin görselini sıkıştırıp 'poll-media' bucket'ına yükler.
  ///
  /// Pipeline:
  ///   1. ImageService.compress() → WebP %82 (fallback JPEG %85)
  ///   2. Sıkıştırılmış bytes Supabase Storage'a yüklenir
  ///   3. Public URL döner
  ///
  /// Çifte sıkıştırma ve küçük dosya senaryoları ImageService tarafından
  /// otomatik olarak ele alınır (orijinal geçirilir).
  Future<String> _uploadOptionImage(
    String userId,
    String pollId,
    String fileTag,
    XFile file,
  ) async {
    // Sıkıştır: WebP > JPEG > orijinal (otomatik fallback)
    final result = await ImageService.compress(file);

    // Storage path: uzantı sıkıştırma sonucuna göre belirlenir (.webp / .jpg)
    final storagePath = '$userId/$pollId/$fileTag.${result.extension}';

    await _client.storage.from('poll-media').uploadBinary(
          storagePath,
          result.bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: result.mimeType,
          ),
        );

    return _client.storage.from('poll-media').getPublicUrl(storagePath);
  }

  /// Harici bir URL'den gorsel indirir ve 'poll-media' bucket'ina yukler.
  ///
  /// Kullanici bir dis URL girdiginde (ornegin Wikipedia veya baska bir kaynak),
  /// gorsel once bu metot araciligiyla kendi Supabase Storage'imiza kopyalanir.
  /// Boylece uygulama HICBIR ZAMAN calisma aninda ucuncu parti bir gorsel
  /// sunucusuna dogrudan [Image.network] istegi atmaz.
  ///
  /// [userId]    : Mevcut kullanici ID'si (author_id).
  /// [pollId]    : Olusturulan swayin ID'si.
  /// [optionKey] : Secenek anahtari ('A', 'B', 'YES' vb.).
  /// [sourceUrl] : Indirilecek harici gorsel URL'i.
  ///
  /// Donus degeri: 'poll-media' bucket'indaki kendi Supabase public URL'imiz.
  /// Storage path deseni [_uploadOptionImage] ile birebir aynidir:
  ///   userId/pollId/optionKey.extension
  Future<String> uploadImageFromUrl({
    required String userId,
    required String pollId,
    required String optionKey,
    required String sourceUrl,
  }) async {
    // Wikimedia ve diger kaynaklara karsi nazik bir User-Agent kullaniriz (sadece ASCII).
    // Bkz. https://meta.wikimedia.org/wiki/User-Agent_policy
    const userAgent =
        'SwayItApp/1.0 (swayitapp@example.com; external image proxy)';

    final httpClient = HttpClient();
    try {
      final req = await httpClient.getUrl(Uri.parse(sourceUrl));
      req.headers.set('User-Agent', userAgent);
      // Wikimedia CDN bilinmeyen Referer'lari 403 ile reddedebilir.
      req.headers.set('Referer', 'https://commons.wikimedia.org/');
      req.headers.set('Accept', 'image/png,image/jpeg,image/*,*/*;q=0.8');
      req.headers.set('Accept-Language', 'en-US,en;q=0.9');

      final res = await req.close();
      if (res.statusCode >= 400) {
        throw Exception(
          'Harici gorsel indirilemedi (HTTP ${res.statusCode}): $sourceUrl',
        );
      }

      final builder = BytesBuilder();
      await for (final chunk in res) {
        builder.add(chunk);
      }
      final bytes = builder.toBytes();

      // Uzantiyi URL'den cikar (ornegin: '.svg.png' → 'png')
      final urlPath = Uri.parse(sourceUrl).path;
      final lastSegment = urlPath.split('/').last;
      final dotIdx = lastSegment.lastIndexOf('.');
      final extension = dotIdx >= 0
          ? lastSegment.substring(dotIdx + 1).toLowerCase()
          : 'jpg';

      final storagePath = '$userId/$pollId/$optionKey.$extension';

      await _client.storage.from('poll-media').uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(upsert: true),
          );

      return _client.storage.from('poll-media').getPublicUrl(storagePath);
    } finally {
      httpClient.close();
    }
  }

}

