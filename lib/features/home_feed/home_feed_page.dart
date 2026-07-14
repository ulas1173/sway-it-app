import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/categories/category_providers.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/poll.dart';
import '../swipe/swipe_feed_page.dart';

/// Kesif ekrani: "Tumu" + kategori sekmeleri, 2 sutunlu grid. Bir kareye
/// dokununca TAM EKRAN Sway (swipe) ekranina gecilir; o kategoriden diger
/// anketlerle kesintisiz devam edilir.
class HomeFeedPage extends ConsumerWidget {
  const HomeFeedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return categoriesAsync.when(
      data: (categories) => DefaultTabController(
        length: categories.length + 1,
        child: Scaffold(
          appBar: AppBar(
            leadingWidth: 96,
            leading: const Padding(
              padding: EdgeInsets.only(left: 8),
              child: CoinBalanceChip(),
            ),
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SwayLogo(),
                const SizedBox(width: 8),
                Text('Keşfet', style: Theme.of(context).appBarTheme.titleTextStyle),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.15),
                  child: Icon(Icons.person, size: 18, color: Theme.of(context).colorScheme.primary),
                ),
              ),
            ],
            bottom: TabBar(
              isScrollable: true,
              tabs: [
                const Tab(text: 'Tümü'),
                ...categories.map((c) => Tab(text: c.name)),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              const _CategoryGrid(categoryId: null),
              ...categories.map((c) => _CategoryGrid(categoryId: c.id)),
            ],
          ),
        ),
      ),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Kategoriler yüklenemedi: $e'))),
    );
  }
}

class _CategoryGrid extends ConsumerWidget {
  const _CategoryGrid({required this.categoryId});

  final String? categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(homeFeedProvider(categoryId));

    return feedAsync.when(
      data: (polls) {
        if (polls.isEmpty) {
          return const Center(child: Text('Bu kategoride henüz anket yok.'));
        }
        return PollGrid(polls: polls);
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Yüklenemedi: $e')),
    );
  }
}

class PollGrid extends StatelessWidget {
  const PollGrid({super.key, required this.polls});

  final List<Poll> polls;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.75,
      ),
      itemCount: polls.length,
      itemBuilder: (context, index) => _GridPollCard(poll: polls[index]),
    );
  }
}

class _GridPollCard extends StatelessWidget {
  const _GridPollCard({required this.poll});

  final Poll poll;

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = poll.options.isNotEmpty ? poll.options.first.imageUrl : null;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SwipeFeedPage(categoryId: poll.categoryId, initialPollId: poll.id),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            thumbnailUrl != null
                ? Image.network(thumbnailUrl, fit: BoxFit.cover)
                : Container(color: Colors.grey.shade300),
            if (poll.pollType == 'ab')
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.45),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.compare_arrows, size: 14, color: Colors.white),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
                child: Text(
                  poll.question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
