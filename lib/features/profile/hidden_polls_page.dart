import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/polls/hidden_poll_repository.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/poll.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/polls/swipe_feed_provider.dart';
import '../../core/profile/profile_providers.dart';
import '../home/home_page.dart';
import 'profile_page.dart';

/// Gizlenen Swayler listesi sayfasi
class HiddenPollsPage extends ConsumerStatefulWidget {
  const HiddenPollsPage({super.key});

  @override
  ConsumerState<HiddenPollsPage> createState() => _HiddenPollsPageState();
}

class _HiddenPollsPageState extends ConsumerState<HiddenPollsPage> {
  final _scrollController = ScrollController();
  final List<Poll> _polls = [];
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;

  final Set<String> _unhidingIds = {};
  static const int _pageSize = 20;

  @override
  void initState() {
    super.initState();
    _loadMore();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _isLoadingMore) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    setState(() {
      _isLoadingMore = true;
      _error = null;
    });

    try {
      final page = await ref
          .read(hiddenPollRepositoryProvider)
          .getHiddenPolls(offset: _polls.length, limit: _pageSize);

      if (!mounted) return;
      setState(() {
        _polls.addAll(page);
        _hasMore = page.length == _pageSize;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _unhide(Poll poll) async {
    setState(() => _unhidingIds.add(poll.id));
    try {
      await ref.read(hiddenPollRepositoryProvider).unhidePoll(poll.id);
      if (!mounted) return;
      ref.invalidate(homeFeedProvider);
      ref.invalidate(followingFeedProvider);
      ref.invalidate(swipeFeedProvider);
      final userId = supabase.auth.currentUser?.id;
      if (userId != null) {
        ref.invalidate(createdPollsProvider(userId));
        ref.invalidate(favoritedPollsProvider(userId));
        ref.invalidate(voteHistoryProvider(userId));
      }
      setState(() => _polls.removeWhere((p) => p.id == poll.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Sway görünür hale getirildi.',
              style: GoogleFonts.inter(fontSize: 14),
            ),
            backgroundColor: AppTheme.emerald,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('İşlem başarısız: $e', style: GoogleFonts.inter(fontSize: 14)),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _unhidingIds.remove(poll.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gizlenen Swayler')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_polls.isEmpty && _isLoadingMore) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_polls.isEmpty && _error != null) {
      return Center(child: Text('Yüklenemedi: $_error'));
    }
    if (_polls.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.visibility_off,
              size: 56,
              color: AppTheme.secondaryText(context).withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              'Hiç gizlenen sway yok.',
              style: GoogleFonts.inter(
                fontSize: 15,
                color: AppTheme.secondaryText(context),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      itemCount: _polls.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _polls.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final poll = _polls[index];
        final isUnhiding = _unhidingIds.contains(poll.id);

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard(context),
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppTheme.softShadowSmall,
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark 
                  ? Colors.white.withValues(alpha: 0.05) 
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: GestureDetector(
            onTap: () {
              if (poll.isAnonymous) return;
              if (poll.authorId == supabase.auth.currentUser?.id) {
                ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfilePage(userId: poll.authorId)),
              );
            },
            child: poll.isAnonymous
                ? CircleAvatar(
                    radius: 22,
                    backgroundColor: AppTheme.primaryBrand.withValues(alpha: 0.12),
                    child: Icon(Icons.person, size: 24, color: AppTheme.primaryBrand),
                  )
                : UserAvatar(userId: poll.authorId, radius: 22),
          ),
          title: Text(
            poll.question,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryText(context),
            ),
          ),
          subtitle: GestureDetector(
            onTap: () {
              if (poll.isAnonymous) return;
              if (poll.authorId == supabase.auth.currentUser?.id) {
                ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfilePage(userId: poll.authorId)),
              );
            },
            child: Text(
              poll.isAnonymous ? 'Anonim' : '@${poll.authorUsername ?? "bilinmiyor"}',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppTheme.secondaryText(context),
              ),
            ),
          ),
          trailing: isUnhiding
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : OutlinedButton(
                  onPressed: () => _unhide(poll),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryText(context),
                    side: BorderSide(color: AppTheme.hairline(context)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  child: const Text('Göster'),
                ),
          ),
        );
      },
    );
  }
}
