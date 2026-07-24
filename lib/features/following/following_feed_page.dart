import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/polls/home_feed_provider.dart';
import '../home_feed/home_feed_page.dart';

/// Sadece takip edilen kullanicilarin actigi swayleri gosteren ekran.
/// Alt gezinme cubugunda "+" butonunun yanindaki ikonla acilir.
class FollowingFeedPage extends ConsumerWidget {
  const FollowingFeedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(followingFeedProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Takip Ettiklerim')),
      body: feedAsync.when(
        data: (polls) {
          if (polls.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Henüz kimseyi takip etmiyorsun.\nBirini takip ettiğinde sway\'leri burada görünecek.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            );
          }
          return PollGrid(
            polls: polls,
            onRefresh: () async {
              ref.invalidate(followingFeedProvider);
              await ref.read(followingFeedProvider.future);
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Yüklenemedi: $e')),
      ),
    );
  }
}
