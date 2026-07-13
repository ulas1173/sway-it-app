import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/profile/profile_repository.dart';
import '../../core/supabase/supabase_service.dart';
import '../../models/poll.dart';
import '../preferences/category_preferences_page.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key, this.userId});

  /// Baskasinin profiline gitmek icin kullanilir; null ise kendi profilin.
  final String? userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targetUserId = userId ?? supabase.auth.currentUser!.id;
    final isOwnProfile = userId == null;
    final usernameAsync = ref.watch(usernameProvider(targetUserId));
    final hasCreatedAsync = ref.watch(hasCreatedPollProvider(targetUserId));

    return Scaffold(
      appBar: AppBar(
        title: usernameAsync.when(
          data: (name) => Text('@$name'),
          loading: () => const Text('Profil'),
          error: (_, __) => const Text('Profil'),
        ),
        actions: isOwnProfile
            ? [
                IconButton(
                  icon: const Icon(Icons.tune),
                  tooltip: 'İlgi alanların',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CategoryPreferencesPage()),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.logout),
                  tooltip: 'Çıkış yap',
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
                ),
              ]
            : null,
      ),
      body: hasCreatedAsync.when(
        data: (hasCreated) {
          if (!hasCreated) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Hiç Sway\'i yok',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
            );
          }
          return DefaultTabController(
            length: 3,
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'Swaylediklerim'),
                    Tab(text: 'Açılan Oylamalar'),
                    Tab(text: 'Favoriler'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _VoteHistoryTab(userId: targetUserId),
                      _PollListTab(userId: targetUserId, mode: _PollListMode.created),
                      _PollListTab(userId: targetUserId, mode: _PollListMode.favorited),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Profil yüklenemedi: $e')),
      ),
    );
  }
}

enum _PollListMode { created, favorited }

/// "Açılan Oylamalar" ve "Favoriler" sekmeleri icin ortak liste görünümü.
class _PollListTab extends ConsumerWidget {
  const _PollListTab({required this.userId, required this.mode});

  final String userId;
  final _PollListMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pollsAsync = mode == _PollListMode.created
        ? ref.watch(createdPollsProvider(userId))
        : ref.watch(favoritedPollsProvider(userId));

    return pollsAsync.when(
      data: (polls) {
        if (polls.isEmpty) {
          return const Center(child: Text('Burada henüz bir şey yok.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: polls.length,
          itemBuilder: (context, index) => _PollTile(poll: polls[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Yüklenemedi: $e')),
    );
  }
}

/// "Swaylediklerim" sekmesi: hangi anketlere ne oy verdigini gosterir.
class _VoteHistoryTab extends ConsumerWidget {
  const _VoteHistoryTab({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(voteHistoryProvider(userId));

    return historyAsync.when(
      data: (entries) {
        if (entries.isEmpty) {
          return const Center(child: Text('Henüz sonuçlanmış bir sway yok.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: entries.length,
          itemBuilder: (context, index) => _PollTile(
            poll: entries[index].poll,
            highlightOptionId: entries[index].chosenOption.id,
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Yüklenemedi: $e')),
    );
  }
}

/// Tek bir anketi kucuk bir kart halinde gosterir: kucuk gorsel + soru +
/// (varsa) kullanicinin verdigi oy + o secene\u011fin yuzdesi. Dikey olarak
/// alt alta dizilen bu kartlar, listeyi olusturur.
class _PollTile extends ConsumerWidget {
  const _PollTile({required this.poll, this.highlightOptionId});

  final Poll poll;
  final String? highlightOptionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(pollResultsProvider(poll.id));
    final thumbnailUrl = poll.options.isNotEmpty ? poll.options.first.imageUrl : null;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: thumbnailUrl != null
                  ? Image.network(thumbnailUrl, width: 56, height: 56, fit: BoxFit.cover)
                  : Container(width: 56, height: 56, color: Colors.grey.shade300),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(poll.question, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  resultsAsync.when(
                    data: (results) => _buildResultLine(results),
                    loading: () => const SizedBox(
                      height: 12,
                      width: 12,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultLine(Map<String, Map<String, dynamic>> results) {
    if (highlightOptionId != null && results.containsKey(highlightOptionId)) {
      final r = results[highlightOptionId]!;
      return Text(
        'Senin oyun: %${r['vote_percentage']}',
        style: const TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.w600),
      );
    }
    // Vurgulanacak bir oy yoksa (kendi actigi/favoriledigi anket): en yuksek
    // yuzdeli secenegi goster.
    if (results.isEmpty) return const SizedBox.shrink();
    final sorted = results.values.toList()
      ..sort((a, b) => (b['vote_percentage'] as num).compareTo(a['vote_percentage'] as num));
    final top = sorted.first;
    return Text(
      '${top['option_key']} · %${top['vote_percentage']}',
      style: const TextStyle(color: Colors.blueGrey),
    );
  }
}
