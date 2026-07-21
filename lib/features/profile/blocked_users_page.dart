import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/profile/block_repository.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/profile.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/polls/swipe_feed_provider.dart';
import '../home/home_page.dart';
import 'profile_page.dart';

/// Engellenenler listesi sayfasi: follow_list_page.dart ile ayni gorsel dili,
/// ayni sayfalama deseni (lazy loading). Her satirda kullanici + "Engeli Kaldir"
/// butonu.
class BlockedUsersPage extends ConsumerStatefulWidget {
  const BlockedUsersPage({super.key});

  @override
  ConsumerState<BlockedUsersPage> createState() => _BlockedUsersPageState();
}

class _BlockedUsersPageState extends ConsumerState<BlockedUsersPage> {
  final _scrollController = ScrollController();
  final List<Profile> _profiles = [];
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;

  // Unblock islemi devam eden kullanici id'leri - birden fazla olabilir
  final Set<String> _unblockingIds = {};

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
          .read(blockRepositoryProvider)
          .getBlockedUsers(offset: _profiles.length);

      if (!mounted) return;
      setState(() {
        _profiles.addAll(page);
        _hasMore = page.length == blockListPageSize;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _unblock(Profile profile) async {
    setState(() => _unblockingIds.add(profile.id));
    try {
      await ref.read(blockRepositoryProvider).unblock(profile.id);
      if (!mounted) return;
      ref.invalidate(homeFeedProvider);
      ref.invalidate(followingFeedProvider);
      ref.invalidate(swipeFeedProvider);
      setState(() => _profiles.removeWhere((p) => p.id == profile.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '@${profile.username} engeli kaldırıldı.',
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
      if (mounted) setState(() => _unblockingIds.remove(profile.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Engellenenler')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_profiles.isEmpty && _isLoadingMore) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_profiles.isEmpty && _error != null) {
      return Center(child: Text('Yüklenemedi: $_error'));
    }
    if (_profiles.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.block,
              size: 56,
              color: AppTheme.secondaryText(context).withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              'Hiç engellenen kullanıcı yok.',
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
      itemCount: _profiles.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _profiles.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final profile = _profiles[index];
        final isUnblocking = _unblockingIds.contains(profile.id);

        return ListTile(
          leading: GestureDetector(
            onTap: () {
              if (profile.id == supabase.auth.currentUser?.id) {
                ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfilePage(userId: profile.id)),
              );
            },
            child: UserAvatar(userId: profile.id, radius: 22),
          ),
          title: GestureDetector(
            onTap: () {
              if (profile.id == supabase.auth.currentUser?.id) {
                ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfilePage(userId: profile.id)),
              );
            },
            child: Text(
              '@${profile.username}',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryText(context),
              ),
            ),
          ),
          trailing: isUnblocking
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : OutlinedButton(
                  onPressed: () => _unblock(profile),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryText(context),
                    side: BorderSide(color: AppTheme.hairline(context)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  child: const Text('Engeli Kaldır'),
                ),
        );
      },
    );
  }
}
