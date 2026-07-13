import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/categories/category_providers.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/polls/vote_repository.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/poll.dart';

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
            title: const Text('Keşfet'),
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
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Yüklenemedi: $e')),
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
      borderRadius: BorderRadius.circular(12),
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => _PollDetailSheet(poll: poll),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            thumbnailUrl != null
                ? Image.network(thumbnailUrl, fit: BoxFit.cover)
                : Container(color: Colors.grey.shade300),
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

/// Grid'de bir ankete dokununca acilan detay: gorsel(ler), soru, anlik
/// yuzdeler VE (uygunsa) oy verme butonlari. Kendi anketine, zaten oy
/// verdigin bir ankete ya da sonuclanmis bir ankete oy veremezsin - bu
/// durumlarda sadece sonuclar gosterilir.
class _PollDetailSheet extends ConsumerStatefulWidget {
  const _PollDetailSheet({required this.poll});

  final Poll poll;

  @override
  ConsumerState<_PollDetailSheet> createState() => _PollDetailSheetState();
}

class _PollDetailSheetState extends ConsumerState<_PollDetailSheet> {
  bool _isLoadingVoteStatus = true;
  bool _isSubmittingVote = false;
  String? _myVoteOptionId;

  bool get _isOwnPoll => widget.poll.authorId == supabase.auth.currentUser?.id;
  bool get _canVote =>
      !_isOwnPoll && !widget.poll.isConcluded && _myVoteOptionId == null;

  @override
  void initState() {
    super.initState();
    _loadVoteStatus();
  }

  Future<void> _loadVoteStatus() async {
    final myVote = await ref.read(voteRepositoryProvider).getMyVote(widget.poll.id);
    if (mounted) {
      setState(() {
        _myVoteOptionId = myVote;
        _isLoadingVoteStatus = false;
      });
    }
  }

  Future<void> _handleVote(String optionId) async {
    setState(() => _isSubmittingVote = true);
    try {
      await ref.read(voteRepositoryProvider).castVote(pollId: widget.poll.id, optionId: optionId);
      // Yuzdelerin taze cekilmesi icin onbellegi temizle - aksi halde eski
      // (oy oncesi) yuzdeler gorunmeye devam eder.
      ref.invalidate(pollResultsProvider(widget.poll.id));
      if (mounted) setState(() => _myVoteOptionId = optionId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Oy kaydedilemedi: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmittingVote = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final poll = widget.poll;
    final resultsAsync = ref.watch(pollResultsProvider(poll.id));
    final votableOptions =
        poll.options.where((o) => o.optionKey == 'A' || o.optionKey == 'B' || o.optionKey == 'YES');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(poll.question,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    children: votableOptions
                        .map((o) => Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: o.imageUrl != null
                                      ? Image.network(o.imageUrl!, fit: BoxFit.cover)
                                      : Container(color: Colors.grey.shade300),
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                  if (poll.pollType == 'ab') const VsBadge(),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_isLoadingVoteStatus)
              const Center(child: CircularProgressIndicator())
            else if (_isOwnPoll)
              const Text('Bu senin anketin.', style: TextStyle(color: Colors.grey))
            else if (poll.isConcluded)
              const Text('Bu anket sonuçlandı.', style: TextStyle(color: Colors.grey))
            else if (_myVoteOptionId != null)
              const Text('Bu ankete zaten oy verdin.', style: TextStyle(color: Colors.grey))
            else
              Row(
                children: poll.options
                    .where((o) =>
                        o.optionKey == 'A' || o.optionKey == 'B' || o.optionKey == 'YES' || o.optionKey == 'NO')
                    .map((o) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FilledButton(
                              onPressed: _isSubmittingVote ? null : () => _handleVote(o.id),
                              child: Text(_optionButtonLabel(o)),
                            ),
                          ),
                        ))
                    .toList(),
              ),
            const SizedBox(height: 16),
            resultsAsync.when(
              data: (results) => Column(
                children: results.values.map((r) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Text(r['option_key'] as String,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: (r['vote_percentage'] as num) / 100,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('%${r['vote_percentage']}'),
                      ],
                    ),
                  );
                }).toList(),
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const Text('Sonuçlar yüklenemedi'),
            ),
          ],
        ),
      ),
    );
  }

  String _optionButtonLabel(PollOption option) {
    if (option.label != null && option.label!.isNotEmpty) return option.label!;
    if (option.optionKey == 'YES') return 'Evet';
    if (option.optionKey == 'NO') return 'Hayır';
    return option.optionKey; // 'A' | 'B'
  }
}
