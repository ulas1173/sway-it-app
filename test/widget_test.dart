// Basit smoke testler: uygulamanin genel widget agacini kurmak Supabase
// baglantisi gerektirdigi icin (main() -> Supabase.initialize), burada
// Supabase'e bagimli olmayan, saf Dart/Flutter mantigini test ediyoruz.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sway_it_app/models/poll.dart';

void main() {
  group('formatRelativeTime', () {
    test('bir dakikadan az ise "şimdi" döner', () {
      final now = DateTime.now();
      expect(formatRelativeTime(now), 'şimdi');
    });

    test('dakika farkını "Xdk" olarak döner', () {
      final fiveMinutesAgo = DateTime.now().subtract(const Duration(minutes: 5));
      expect(formatRelativeTime(fiveMinutesAgo), '5dk');
    });

    test('saat farkını "Xsa" olarak döner', () {
      final threeHoursAgo = DateTime.now().subtract(const Duration(hours: 3));
      expect(formatRelativeTime(threeHoursAgo), '3sa');
    });

    test('gün farkını "Xg" olarak döner', () {
      final twoDaysAgo = DateTime.now().subtract(const Duration(days: 2));
      expect(formatRelativeTime(twoDaysAgo), '2g');
    });
  });

  group('Poll', () {
    Poll buildPoll({
      required List<PollOption> options,
      DateTime? closesAt,
      DateTime? closedAt,
      bool isAnonymous = false,
      String? authorUsername,
    }) {
      return Poll(
        id: 'poll-1',
        authorId: 'author-1',
        pollType: 'ab',
        question: 'Test sorusu?',
        categoryId: 'cat-1',
        isAnonymous: isAnonymous,
        closesAt: closesAt ?? DateTime.now().add(const Duration(hours: 1)),
        closedAt: closedAt,
        createdAt: DateTime.now(),
        options: options,
        authorUsername: authorUsername,
      );
    }

    test('optionA/optionB option_key üzerinden doğru eşleşir', () {
      final poll = buildPoll(options: const [
        PollOption(id: 'opt-a', optionKey: 'A'),
        PollOption(id: 'opt-b', optionKey: 'B'),
      ]);

      expect(poll.optionA?.id, 'opt-a');
      expect(poll.optionB?.id, 'opt-b');
      expect(poll.optionYes, isNull);
      expect(poll.optionNo, isNull);
    });

    test('isConcluded: closes_at geçmişse true döner', () {
      final poll = buildPoll(
        options: const [],
        closesAt: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      expect(poll.isConcluded, isTrue);
    });

    test('isConcluded: closed_at doluysa süre dolmamış olsa da true döner', () {
      final poll = buildPoll(
        options: const [],
        closesAt: DateTime.now().add(const Duration(hours: 1)),
        closedAt: DateTime.now(),
      );
      expect(poll.isConcluded, isTrue);
    });

    test('isConcluded: aktif ankette false döner', () {
      final poll = buildPoll(
        options: const [],
        closesAt: DateTime.now().add(const Duration(hours: 1)),
      );
      expect(poll.isConcluded, isFalse);
    });

    test('displayAuthorName: anonim ankette "Anonim" döner', () {
      final poll = buildPoll(options: const [], isAnonymous: true, authorUsername: 'ahmet');
      expect(poll.displayAuthorName, 'Anonim');
    });

    test('displayAuthorName: kullanıcı adı biliniyorsa onu döner', () {
      final poll = buildPoll(options: const [], authorUsername: 'ahmet');
      expect(poll.displayAuthorName, 'ahmet');
    });

    test('displayAuthorName: kullanıcı adı bilinmiyorsa "Biri" döner', () {
      final poll = buildPoll(options: const []);
      expect(poll.displayAuthorName, 'Biri');
    });
  });

  group('FirstOrNullX', () {
    test('boş listede null döner', () {
      expect(<int>[].firstOrNull, isNull);
    });

    test('dolu listede ilk elemanı döner', () {
      expect([1, 2, 3].firstOrNull, 1);
    });
  });
}
