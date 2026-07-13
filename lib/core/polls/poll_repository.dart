import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase/supabase_service.dart';

class PollRepository {
  final SupabaseClient _client = supabase;

  /// Yeni bir anket olusturur: once polls satirini ekler, sonra her secenek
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
      throw StateError('Anket olusturmak icin giris yapilmis olmali');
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

    if (pollType == 'single') {
      // Tekli ankette tek gorsel var, ama votes.option_id bir poll_option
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
  }

  Future<String> _uploadOptionImage(
    String userId,
    String pollId,
    String fileTag,
    XFile file,
  ) async {
    final Uint8List bytes = await file.readAsBytes();
    final extension = _extensionFromFileName(file.name);
    final storagePath = '$userId/$pollId/$fileTag.$extension';

    await _client.storage.from('poll-media').uploadBinary(
          storagePath,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );

    return _client.storage.from('poll-media').getPublicUrl(storagePath);
  }

  String _extensionFromFileName(String fileName) {
    final parts = fileName.split('.');
    if (parts.length < 2) return 'jpg';
    return parts.last.toLowerCase();
  }
}
