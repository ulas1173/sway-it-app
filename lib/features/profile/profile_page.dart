import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/profile/block_repository.dart';
import '../../core/profile/follow_repository.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../../models/poll.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/polls/swipe_feed_provider.dart';
import '../preferences/category_preferences_page.dart';
import 'blocked_users_page.dart';
import 'hidden_polls_page.dart';
import 'edit_profile_page.dart';
import 'follow_list_page.dart';
import 'poll_preview_card.dart';

/// Instagram tarzi profil ekrani: ust kisimda avatar + istatistikler,
/// altinda ikon sekmeler (Sway'lerim / Swaylediklerim / Favorilerim) ve
/// her sekme icin kare grid gorunumu.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key, this.userId});

  /// Baskasinin profiline gitmek icin kullanilir; null ise kendi profilin.
  final String? userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targetUserId = userId ?? supabase.auth.currentUser!.id;
    final isOwnProfile = userId == null;
    final usernameAsync = ref.watch(usernameProvider(targetUserId));

    final blockStatusAsync = isOwnProfile ? null : ref.watch(_blockStatusProvider(targetUserId));
    final blockStatus = blockStatusAsync?.valueOrNull ?? BlockStatus.none;
    final isBlockedByMe = blockStatus == BlockStatus.blockedByMe;

    return Scaffold(
      appBar: AppBar(
        title: usernameAsync.when(
          data: (name) => Text('@$name'),
          loading: () => const Text('Profil'),
          error: (_, _) => const Text('Profil'),
        ),
        actions: isOwnProfile
            ? [
                IconButton(
                  icon: Icon(
                    Theme.of(context).brightness == Brightness.dark
                        ? Icons.dark_mode
                        : Icons.light_mode,
                    size: 21,
                  ),
                  tooltip: 'Koyu/Aydınlık mod',
                  onPressed: () {
                    final isDark = Theme.of(context).brightness == Brightness.dark;
                    ref.read(themeModeProvider.notifier).setTheme(
                        isDark ? ThemeMode.light : ThemeMode.dark);
                  },
                ),
                PopupMenuButton<_OwnProfileAction>(
                  icon: const Icon(Icons.more_vert, size: 21),
                  tooltip: 'Daha fazla',
                  color: AppTheme.surfaceCard(context),
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  onSelected: (action) {
                    switch (action) {
                      case _OwnProfileAction.interests:
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CategoryPreferencesPage(),
                          ),
                        );
                      case _OwnProfileAction.hideFavorites:
                        _showHideFavoritesSheet(context, ref, targetUserId);
                      case _OwnProfileAction.blocked:
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const BlockedUsersPage()),
                        );
                      case _OwnProfileAction.hiddenPolls:
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const HiddenPollsPage()),
                        );
                      case _OwnProfileAction.signOut:
                        ref.read(authRepositoryProvider).signOut();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: _OwnProfileAction.interests,
                      child: Row(
                        children: [
                          Icon(Icons.tune, size: 18, color: AppTheme.primaryText(context)),
                          const SizedBox(width: 12),
                          Text('İlgi Alanlarım',
                              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.primaryText(context))),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _OwnProfileAction.blocked,
                      child: Row(
                        children: [
                          Icon(Icons.block, size: 18, color: AppTheme.primaryText(context)),
                          const SizedBox(width: 12),
                          Text('Engellenenler',
                              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.primaryText(context))),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _OwnProfileAction.hiddenPolls,
                      child: Row(
                        children: [
                          Icon(Icons.visibility_off_outlined, size: 18, color: AppTheme.primaryText(context)),
                          const SizedBox(width: 12),
                          Text('Gizlenen Swayler',
                              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.primaryText(context))),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _OwnProfileAction.hideFavorites,
                      child: Row(
                        children: [
                          Icon(Icons.visibility_off, size: 18, color: AppTheme.primaryText(context)),
                          const SizedBox(width: 12),
                          Text('Favorileri Gizle',
                              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.primaryText(context))),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _OwnProfileAction.signOut,
                      child: Row(
                        children: [
                          const Icon(Icons.logout, size: 18, color: AppTheme.carmine),
                          const SizedBox(width: 12),
                          Text('Çıkış Yap',
                              style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.carmine)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 4),
              ]
            : [
                // Baskasinin profilinde: "..." menüsü
                PopupMenuButton<_OtherProfileAction>(
                  icon: const Icon(Icons.more_vert, size: 21),
                  tooltip: 'Daha fazla',
                  color: AppTheme.surfaceCard(context),
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  onSelected: (action) async {
                    switch (action) {
                      case _OtherProfileAction.block:
                        final username = usernameAsync.valueOrNull ?? targetUserId;
                        if (isBlockedByMe) {
                          await _unblockDirectly(
                            context: context,
                            ref: ref,
                            targetUserId: targetUserId,
                            username: username,
                          );
                        } else {
                          await _showBlockConfirmDialog(
                            context: context,
                            ref: ref,
                            targetUserId: targetUserId,
                            username: username,
                          );
                        }
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: _OtherProfileAction.block,
                      child: Row(
                        children: [
                          Icon(isBlockedByMe ? Icons.lock_open : Icons.block, size: 18, color: AppTheme.carmine),
                          const SizedBox(width: 12),
                          Text(isBlockedByMe ? 'Engeli Kaldır' : 'Engelle',
                              style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.carmine)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
      ),
      body: _BlockGuard(
        userId: targetUserId,
        isOwnProfile: isOwnProfile,
        username: usernameAsync.valueOrNull ?? targetUserId,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Menü enum'lari
// ---------------------------------------------------------------------------
enum _OwnProfileAction { interests, hiddenPolls, hideFavorites, blocked, signOut }
enum _OtherProfileAction { block }

// ---------------------------------------------------------------------------
// Favorileri Gizle Onay Sheet'i
// ---------------------------------------------------------------------------
Future<void> _showHideFavoritesSheet(BuildContext context, WidgetRef ref, String userId) async {
  final currentProfile = ref.read(profileProvider(userId)).valueOrNull;
  if (currentProfile == null) return;
  
  bool isHidden = currentProfile.hideFavorites;

  await showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surfaceCard(context),
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (context, setState) {
          final primaryText = AppTheme.primaryText(context);
          final secondaryText = AppTheme.secondaryText(context);
          
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  'Gizlilik',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 24),
                SwitchListTile(
                  title: Text(
                    'Favorilerimi Gizle',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: primaryText,
                    ),
                  ),
                  subtitle: Text(
                    'Diğer kullanıcılar favori sway\'lerini göremez.',
                    style: GoogleFonts.inter(fontSize: 12, color: secondaryText),
                  ),
                  value: isHidden,
                  activeTrackColor: AppTheme.primaryBrand,
                  activeThumbColor: Colors.white,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) async {
                    setState(() => isHidden = value);
                    try {
                      await ref.read(profileRepositoryProvider).updateHideFavorites(userId, value);
                      ref.invalidate(profileProvider(userId));
                    } catch (e) {
                      if (context.mounted) {
                        setState(() => isHidden = !value);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Ayar kaydedilemedi, lütfen tekrar dene.')),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

// ---------------------------------------------------------------------------
// Engelleme onay dialog'u
// ---------------------------------------------------------------------------
Future<void> _showBlockConfirmDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String targetUserId,
  required String username,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surfaceCard(context),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Kullanıcıyı Engelle',
        style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w600, color: AppTheme.primaryText(context)),
      ),
      content: Text(
        '@$username kullanıcısını engellemek istediğinden emin misin?\n\n'
        'Birbirinizi takip etmeyi bırakacaksınız ve swaylerini göremeyeceksiniz.',
        style: GoogleFonts.inter(fontSize: 14, height: 1.5, color: AppTheme.secondaryText(context)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.primaryText(context),
          ),
          child: Text('Vazgeç', style: GoogleFonts.inter(fontWeight: FontWeight.w500)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.carmine,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text('Engelle', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );

  if (confirmed != true) return;
  if (!context.mounted) return;

  try {
    await ref.read(blockRepositoryProvider).block(targetUserId);
    if (!context.mounted) return;
    
    // UI'i guncelle (menu ve sayfayi aninda yenile)
    ref.invalidate(_blockStatusProvider(targetUserId));
    ref.invalidate(homeFeedProvider);
    ref.invalidate(followingFeedProvider);
    ref.invalidate(swipeFeedProvider);
    final me = supabase.auth.currentUser?.id;
    if (me != null) {
      ref.invalidate(voteHistoryProvider(me));
      ref.invalidate(favoritedPollsProvider(me));
    }
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '@$username engellendi.',
          style: GoogleFonts.inter(fontSize: 14),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('İşlem başarısız: $e', style: GoogleFonts.inter(fontSize: 14)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

Future<void> _unblockDirectly({
  required BuildContext context,
  required WidgetRef ref,
  required String targetUserId,
  required String username,
}) async {
  try {
    await ref.read(blockRepositoryProvider).unblock(targetUserId);
    if (!context.mounted) return;
    
    ref.invalidate(_blockStatusProvider(targetUserId));
    ref.invalidate(homeFeedProvider);
    ref.invalidate(followingFeedProvider);
    ref.invalidate(swipeFeedProvider);
    final me = supabase.auth.currentUser?.id;
    if (me != null) {
      ref.invalidate(voteHistoryProvider(me));
      ref.invalidate(favoritedPollsProvider(me));
    }
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('@$username engeli kaldırıldı.', style: GoogleFonts.inter(fontSize: 14)),
        backgroundColor: AppTheme.emerald,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('İşlem başarısız: $e', style: GoogleFonts.inter(fontSize: 14)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// _BlockGuard: profil acilirken engel kontrolu yapar, varsa bos-durum gosterir
// ---------------------------------------------------------------------------
class _BlockGuard extends ConsumerWidget {
  const _BlockGuard({required this.userId, required this.isOwnProfile, required this.username});

  final String userId;
  final bool isOwnProfile;
  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kendi profilimizde engel kontrolu gerekmez
    if (isOwnProfile) {
      return DefaultTabController(
        length: 3,
        child: _ProfileTabs(userId: userId, isOwnProfile: true),
      );
    }

    final blockStatusAsync = ref.watch(_blockStatusProvider(userId));

    return blockStatusAsync.when(
      data: (status) {
        if (status == BlockStatus.blockedByMe) {
          return _BlockedScreen(userId: userId, username: username, isBlockedByMe: true);
        } else if (status == BlockStatus.blockedByThem) {
          return _BlockedScreen(userId: userId, username: username, isBlockedByMe: false);
        }
        return DefaultTabController(
          length: 3,
          child: _ProfileTabs(userId: userId, isOwnProfile: false),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => DefaultTabController(
        // Hata durumunda normal profili gostermeye devam et
        length: 3,
        child: _ProfileTabs(userId: userId, isOwnProfile: false),
      ),
    );
  }
}

enum BlockStatus { none, blockedByMe, blockedByThem }

/// Her iki yonlu engel durumunu cozen provider
final _blockStatusProvider = FutureProvider.autoDispose.family<BlockStatus, String>((ref, userId) async {
  final repo = ref.read(blockRepositoryProvider);
  final isBlockedByMe = await repo.isBlocked(userId);
  if (isBlockedByMe) return BlockStatus.blockedByMe;
  final isBlockedEitherWay = await repo.isBlockedEitherWay(userId);
  return isBlockedEitherWay ? BlockStatus.blockedByThem : BlockStatus.none;
});

/// Herhangi bir yonde engel varsa gosterilen bos-durum ekrani.
/// Eger biz engellediysek "Engeli Kaldir" butonu da cikarir.
class _BlockedScreen extends ConsumerStatefulWidget {
  const _BlockedScreen({required this.userId, required this.username, required this.isBlockedByMe});

  final String userId;
  final String username;
  final bool isBlockedByMe;

  @override
  ConsumerState<_BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends ConsumerState<_BlockedScreen> {
  bool _isUnblocking = false;

  Future<void> _unblock() async {
    setState(() => _isUnblocking = true);
    try {
      await ref.read(blockRepositoryProvider).unblock(widget.userId);
      if (!mounted) return;
      ref.invalidate(_blockStatusProvider(widget.userId));
      ref.invalidate(homeFeedProvider);
      ref.invalidate(followingFeedProvider);
      ref.invalidate(swipeFeedProvider);
      final me = supabase.auth.currentUser?.id;
      if (me != null) {
        ref.invalidate(voteHistoryProvider(me));
        ref.invalidate(favoritedPollsProvider(me));
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '@${widget.username} engeli kaldırıldı.',
            style: GoogleFonts.inter(fontSize: 14),
          ),
          backgroundColor: AppTheme.emerald,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('İşlem başarısız: $e', style: GoogleFonts.inter(fontSize: 14)),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUnblocking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.pillBackground(context),
                shape: BoxShape.circle,
                boxShadow: AppTheme.softShadowSmall,
              ),
              child: Icon(
                widget.isBlockedByMe ? Icons.block : Icons.lock_outline_rounded,
                size: 36,
                color: AppTheme.secondaryText(context),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              widget.isBlockedByMe ? '@${widget.username} engellendi' : 'Bu profili görüntüleyemiyorsun.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.isBlockedByMe 
                  ? 'Engeli kaldırdığında tekrar swaylerini görebilir ve birbirinizi takip edebilirsiniz.' 
                  : 'Bu kullanıcının içerikleri artık sana görünmüyor.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppTheme.secondaryText(context),
                height: 1.5,
              ),
            ),
            if (widget.isBlockedByMe) ...[
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.carmine,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _isUnblocking ? null : _unblock,
                  child: _isUnblocking 
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text('Engeli Kaldır', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}


class _ProfileTabs extends ConsumerStatefulWidget {
  const _ProfileTabs({required this.userId, required this.isOwnProfile});

  final String userId;
  final bool isOwnProfile;

  @override
  ConsumerState<_ProfileTabs> createState() => _ProfileTabsState();
}

class _ProfileTabsState extends ConsumerState<_ProfileTabs> {
  TabController? _tabController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newController = DefaultTabController.of(context);
    if (_tabController != newController) {
      _tabController?.removeListener(_handleTabChange);
      _tabController = newController;
      _tabController?.addListener(_handleTabChange);
    }
  }

  @override
  void dispose() {
    _tabController?.removeListener(_handleTabChange);
    super.dispose();
  }

  void _handleTabChange() {
    if (_tabController?.indexIsChanging ?? false) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final userId = widget.userId;
    final isOwnProfile = widget.isOwnProfile;

    // Sayimlar icin ayni provider'lari kullaniyoruz (Riverpod otomatik
    // onbelleklendigi icin sekme icerikleri de bunlari tekrar cekmeyecek,
    // ekstra bir ag istegi olusmaz).
    final createdCount = ref.watch(createdPollsProvider(userId)).valueOrNull?.length;
    final votedCount = ref.watch(voteHistoryProvider(userId)).valueOrNull?.length;
    final favCount = ref.watch(favoritedPollsProvider(userId)).valueOrNull?.length;
    final hideFavorites = ref.watch(profileProvider(userId)).valueOrNull?.hideFavorites ?? false;

    final tabController = DefaultTabController.of(context);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SwayRefreshControl(
            onRefresh: () async {
              ref.invalidate(profileProvider(userId));
              ref.invalidate(createdPollsProvider(userId));
              ref.invalidate(voteHistoryProvider(userId));
              ref.invalidate(favoritedPollsProvider(userId));
              ref.invalidate(followersCountProvider(userId));
              ref.invalidate(followingCountProvider(userId));
              
              try {
                await Future.wait([
                  ref.read(profileProvider(userId).future),
                  ref.read(createdPollsProvider(userId).future),
                  ref.read(voteHistoryProvider(userId).future),
                  ref.read(favoritedPollsProvider(userId).future),
                  ref.read(followersCountProvider(userId).future),
                  ref.read(followingCountProvider(userId).future),
                ]);
              } catch (_) {}
            },
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: () => _openAvatarViewer(context, ref, userId),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.surfaceCard(context),
                        border: Border.all(color: scheme.primary.withValues(alpha: 0.16), width: 1.5),
                        boxShadow: AppTheme.softShadowSmall,
                      ),
                      child: UserAvatar(userId: userId, radius: 48),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _FollowStatsRow(userId: userId),
                  const SizedBox(height: 12),
                  if (isOwnProfile)
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Profili Düzenle'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const EditProfilePage()),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).brightness == Brightness.dark 
                            ? AppTheme.darkCardElevated 
                            : Colors.black.withValues(alpha: 0.05),
                        foregroundColor: Theme.of(context).brightness == Brightness.dark 
                            ? Colors.white 
                            : AppTheme.lightInk,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                    )
                  else
                    _FollowButton(userId: userId),
                  const SizedBox(height: 12),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard(context),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: AppTheme.softShadowSmall,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _StatCounter(
                          label: isOwnProfile ? "Sway'lerim" : "Sway'leri",
                          value: createdCount,
                        ),
                        _StatDivider(),
                        _StatCounter(
                          label: isOwnProfile ? 'Swaylediklerim' : 'Swaylediği',
                          value: votedCount,
                        ),
                        _StatDivider(),
                        _StatCounter(
                          label: isOwnProfile ? 'Favorilerim' : 'Favorileri',
                          value: favCount,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SliverTabBarDelegate(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ProfileTabSelector(
                    controller: tabController,
                    isOwnProfile: isOwnProfile,
                    hideFavorites: hideFavorites,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          
          if (tabController.index == 0)
            _PollGridTab(
              userId: userId,
              mode: _PollListMode.created,
              emptyText: isOwnProfile
                  ? 'Hiç Sway\'in yok.\nİlk swayini paylaşmak için + butonuna dokun.'
                  : 'Hiç Sway\'i yok.',
            )
          else if (tabController.index == 1)
            _VoteHistoryGridTab(userId: userId)
          else
            _PollGridTab(
              userId: userId,
              mode: _PollListMode.favorited,
              emptyText: 'Hiç favorisi yok.',
            ),
      ],
    );
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverTabBarDelegate({required this.child});
  final Widget child;

  @override
  double get minExtent => 56.0; // 48 (tab selector) + 8 (bottom sizedbox)
  @override
  double get maxExtent => 56.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) => true;
}

/// Instagram tarzi: profil fotografina dokununca tam ekran bir SAYFA
/// ACILMAZ, yerine ekranin ortasinda -disaridaki koyu/yari saydam alana
/// dokununca kapanan- kucuk bir pop-up (dialog) belirir. Fotograf yoksa
/// (varsayilan ikon gosteriliyorsa) buyutulecek bir sey olmadigi icin
/// hicbir sey yapmaz.
void _openAvatarViewer(BuildContext context, WidgetRef ref, String userId) {
  final avatarUrl = ref.read(profileProvider(userId)).valueOrNull?.avatarUrl;
  if (avatarUrl == null) return;

  showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Profil fotoğrafını kapat',
    // Tam siyah degil, %85 oraninda karartilmis yari saydam bir zemin -
    // arkadaki sayfa hafifce sezilir, dikkat tamamen fotografa odaklanir.
    barrierColor: Colors.black.withValues(alpha: 0.85),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) => _AvatarPopup(imageUrl: avatarUrl),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        child: child,
      ),
    ),
  );
}

/// Ekranin ortasinda, orijinal en-boy oranini koruyarak buyuyen, hafif
/// koseleri yuvarlatilmis fotograf onizlemesi. Fotografin disindaki
/// (karartilmis) her yere dokununca pop-up kapanir; fotografin kendisine
/// dokunmak ise kapatmaz.
class _AvatarPopup extends StatelessWidget {
  const _AvatarPopup({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(),
      child: Center(
        child: GestureDetector(
          // Fotografa dokununca event burada tuketilir, disariya (kapatma
          // mantigina) ulasmaz.
          onTap: () {},
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: size.width * 0.85,
              maxHeight: size.height * 0.7,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

class _FollowButton extends ConsumerStatefulWidget {
  const _FollowButton({required this.userId});

  final String userId;

  @override
  ConsumerState<_FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<_FollowButton> {
  bool? _isFollowing;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await ref.read(followRepositoryProvider).isFollowing(widget.userId);
    if (mounted) setState(() => _isFollowing = result);
  }

  Future<void> _toggle() async {
    if (_isFollowing == null || _isBusy) return;
    // Optimistic update: buton metnini/ikonunu aninda tersine ceviriyoruz ki
    // kullanici tepki icin ag isteğini beklemek zorunda kalmasin. Ancak
    // BURADA sadece kendi "takip ediyor muyum" durumumuzu (bool) tersine
    // ceviriyoruz - takipci SAYISI (int) elle +1/-1 artirilmiyor.
    setState(() => _isBusy = true);
    try {
      if (_isFollowing!) {
        await ref.read(followRepositoryProvider).unfollow(widget.userId);
      } else {
        await ref.read(followRepositoryProvider).follow(widget.userId);
      }
      if (mounted) setState(() => _isFollowing = !_isFollowing!);

      // KRITIK DUZELTME (double count bug): Takipci/Takip Edilen sayaclari
      // (followersCountProvider/followingCountProvider) 'follows' tablosunu
      // zaten realtime olarak izliyor (bkz. follow_repository.dart + migration
      // 0012) - insert/delete islemi veritabaninda basariyla tamamlaninca bu
      // stream KENDİLİĞİNDEN taze sayiyi yayinlar. Eskiden burada AYRICA
      // ref.invalidate(...) cagirilarak AYNI stream icin ikinci/rakip bir
      // aboneligin daha olusturulmasi saglaniyordu; ayni INSERT/DELETE olayi
      // hem dogal (mevcut) abonelik hem de invalidate ile yeniden olusturulan
      // abonelik tarafindan islenince sayac kisa bir sure icin cift
      // artiyormus gibi gorunuyordu (1 -> 3). Artik SADECE tek bir stream
      // (source of truth) var - manuel invalidate/artirma YOK.
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('İşlem başarısız: $e')));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isFollowing == null) {
      return const SizedBox(height: 32, width: 32, child: CircularProgressIndicator(strokeWidth: 2));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // "Profili Düzenle" butonuyla birebir aynı renk ve padding tanımları
    final bgColor = isDark ? AppTheme.darkCardElevated : Colors.black.withValues(alpha: 0.05);
    final fgColor = isDark ? Colors.white : AppTheme.lightInk;

    return _isFollowing!
        ? OutlinedButton(
            onPressed: _isBusy ? null : _toggle,
            style: OutlinedButton.styleFrom(
              foregroundColor: fgColor,
              side: BorderSide(color: isDark ? AppTheme.darkBorder : Colors.black.withValues(alpha: 0.1)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
            child: const Text('Takip Ediliyor'),
          )
        : FilledButton(
            onPressed: _isBusy ? null : _toggle,
            style: FilledButton.styleFrom(
              backgroundColor: bgColor,
              foregroundColor: fgColor,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
            child: const Text('Takip Et'),
          );
  }
}

/// Instagram tarzi Takipci / Takip Edilen sayaclari: dokununca ilgili
/// listeyi acar. Sayilar followersCountProvider/followingCountProvider
/// uzerinden canli (realtime) izlenir - CoinBalanceChip'teki bakiye
/// sayaciyla ayni desen (bkz. follow_repository.dart).
class _FollowStatsRow extends ConsumerWidget {
  const _FollowStatsRow({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followersAsync = ref.watch(followersCountProvider(userId));
    final followingAsync = ref.watch(followingCountProvider(userId));

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _FollowStatCounter(
          label: 'Takipçi',
          value: followersAsync.valueOrNull,
          onTap: () => FollowListPage.show(context, userId: userId, mode: FollowListMode.followers),
        ),
        const SizedBox(width: 28),
        _FollowStatCounter(
          label: 'Takip Edilen',
          value: followingAsync.valueOrNull,
          onTap: () => FollowListPage.show(context, userId: userId, mode: FollowListMode.following),
        ),
      ],
    );
  }
}

class _FollowStatCounter extends StatelessWidget {
  const _FollowStatCounter({required this.label, required this.value, required this.onTap});

  final String label;
  final int? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          children: [
            Text(
              '${value ?? '–'}',
              style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.primaryText(context)),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.inter(fontSize: 12, color: AppTheme.secondaryText(context), fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ustteki istatistik sayaci (ornegin "12 Sway'lerim") - SADECE bilgi
/// amaclidir, tiklanamaz. Sekme degistirme yalnizca alttaki gercek
/// sekmelerden (_ProfileTabSelector) yapilir; bu ikisi eskiden karistirilarak
/// bu sayaca dokununca da sekme degisiyordu, artik sadece goruntuleme.
class _StatCounter extends StatelessWidget {
  const _StatCounter({required this.label, required this.value});

  final String label;
  final int? value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            Text(
              '${value ?? '–'}',
              style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppTheme.primaryText(context)),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 11, color: AppTheme.secondaryText(context), fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ozet kartindaki sayaçlar arasinda ince, zarif bir ayrac.
class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: AppTheme.hairline(context));
  }
}

/// iOS tarzi, kaydiran (animasyonlu) segmented control: acik gri hap zemin
/// uzerinde, secili sekmenin altinda beyaz + yumusak golgeli bir kapsul
/// TabController ile senkron sekilde kayar. Eski alti cizgili TabBar'in
/// yerine geciyor.
class _ProfileTabSelector extends StatefulWidget {
  const _ProfileTabSelector({
    required this.controller,
    required this.isOwnProfile,
    required this.hideFavorites,
  });

  final TabController controller;
  final bool isOwnProfile;
  final bool hideFavorites;

  @override
  State<_ProfileTabSelector> createState() => _ProfileTabSelectorState();
}

class _ProfileTabSelectorState extends State<_ProfileTabSelector> {
  List<(IconData, String)> get _segments => widget.isOwnProfile
      ? const [
          (Icons.grid_on_outlined, "Sway'lerim"),
          (Icons.how_to_vote_outlined, 'Swaylediklerim'),
          (Icons.bookmark_border, 'Favorilerim'),
        ]
      : const [
          (Icons.grid_on_outlined, "Sway'leri"),
          (Icons.how_to_vote_outlined, 'Swaylediği'),
          (Icons.bookmark_border, 'Favorileri'),
        ];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void didUpdateWidget(covariant _ProfileTabSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = widget.controller.index;

    // KRITIK DUZELTME: eskiden secili arka plan kapsulu bir Stack icinde
    // ayri/dar bir Container olarak konumlandiriliyordu ve sadece metnin
    // etrafini sariyordu. Artik her sekme, Row icinde bir Expanded'in
    // TAMAMINI dolduran kendi AnimatedContainer'ina sahip - boylece
    // "kutucuk" her zaman kendisine ayrilan o esit alanin tamamini
    // (width: double.infinity) kaplar, sadece metni degil.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 46,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppTheme.pillBackground(context),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: List.generate(_segments.length, (index) {
            final isSelected = index == selectedIndex;
            final (icon, label) = _segments[index];
            final inactiveColor = AppTheme.secondaryText(context);
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.controller.animateTo(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  width: double.infinity,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected ? AppTheme.pillSelected(context) : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: isSelected ? AppTheme.softShadowSmall : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 15, color: isSelected ? AppTheme.primaryBrand : inactiveColor),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          label,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? AppTheme.primaryText(context) : inactiveColor,
                          ),
                        ),
                      ),
                      if (index == 2 && widget.hideFavorites) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.lock_outline, size: 10, color: inactiveColor),
                      ]
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

enum _PollListMode { created, favorited }

class _PollGridTab extends ConsumerWidget {
  const _PollGridTab({required this.userId, required this.mode, required this.emptyText});

  final String userId;
  final _PollListMode mode;
  final String emptyText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwnProfile = userId == supabase.auth.currentUser?.id;
    final profile = ref.watch(profileProvider(userId)).valueOrNull;

    if (mode == _PollListMode.favorited && !isOwnProfile && profile?.hideFavorites == true) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 48, color: AppTheme.secondaryText(context).withValues(alpha: 0.5)),
              const SizedBox(height: 16),
              Text(
                'Bu kullanıcının favori sway\'leri gizli.',
                style: TextStyle(color: AppTheme.secondaryText(context)),
              ),
            ],
          ),
        ),
      );
    }

    final pollsAsync = mode == _PollListMode.created
        ? ref.watch(createdPollsProvider(userId))
        : ref.watch(favoritedPollsProvider(userId));

    return pollsAsync.when(
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: true,
      data: (polls) {
        if (polls.isEmpty) {
          return SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text(emptyText, style: TextStyle(color: AppTheme.secondaryText(context))),
            ),
          );
        } else {
          return SliverPadding(
            padding: const EdgeInsets.all(2),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _PollGridItem(
                  poll: polls[index],
                  highlightOptionId: polls[index].votedOptionId,
                ),
                childCount: polls.length,
              ),
            ),
          );
        }
      },
      loading: () => const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator())),
      error: (e, _) => SliverToBoxAdapter(child: Center(child: Text('Yüklenemedi: $e'))),
    );
  }
}

/// "Swaylediklerim" sekmesi: hangi swaylere ne oy verdigini kare grid'de gosterir.
class _VoteHistoryGridTab extends ConsumerWidget {
  const _VoteHistoryGridTab({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(voteHistoryProvider(userId));

    return historyAsync.when(
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: true,
      data: (entries) {
        if (entries.isEmpty) {
          return SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text(
                'Henüz sonuçlanmış bir sway yok.',
                style: TextStyle(color: AppTheme.secondaryText(context)),
              ),
            ),
          );
        } else {
          return SliverPadding(
            padding: const EdgeInsets.all(2),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _PollGridItem(
                  poll: entries[index].poll,
                  highlightOptionId: entries[index].chosenOption.id,
                ),
                childCount: entries.length,
              ),
            ),
          );
        }
      },
      loading: () => const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator())),
      error: (e, _) => SliverToBoxAdapter(child: Center(child: Text('Yüklenemedi: $e'))),
    );
  }
}

/// Instagram'daki kare gonderi karesine benzer tek bir grid ogesi: gorsel +
/// kucuk bir yuzde rozeti. Dokununca salt-okunur bir onizleme acilir.
class _PollGridItem extends ConsumerWidget {
  const _PollGridItem({required this.poll, this.highlightOptionId});

  final Poll poll;
  final String? highlightOptionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumbnailUrl = poll.options.isNotEmpty ? poll.options.first.imageUrl : null;
    final resultsAsync = ref.watch(pollResultsProvider(poll.id));

    return GestureDetector(
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        // Sayfa arkasi tam siyah/beyaz "kut" bir sheet degil, kendi
        // koseleri yuvarlatilmis premium karti (PollPreviewCard) serbestce
        // yuzdursun diye seffaf - bkz. _PollPreviewSheet.
        backgroundColor: Colors.transparent,
        builder: (_) => _PollPreviewSheet(poll: poll, highlightOptionId: highlightOptionId),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          thumbnailUrl != null
              ? CachedNetworkImage(imageUrl: thumbnailUrl, fit: BoxFit.cover)
              : Container(color: AppTheme.pillBackground(context)),
          if (poll.pollType == 'ab' && highlightOptionId == null)
            Positioned(
              top: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                child: const Icon(Icons.compare_arrows, size: 12, color: Colors.white),
              ),
            ),
          if (highlightOptionId != null)
            Positioned(
              top: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.primaryBrand.withValues(alpha: 0.9),
                      const Color(0xFF8B5CF6).withValues(alpha: 0.9),
                    ],
                  ),
                ),
                child: const Icon(
                  Icons.check,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          if (poll.isConcluded)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Sonuçlandı',
                  style: GoogleFonts.inter(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          // Anonim sway kilit logosu (sadece kullanici kendi profilindeyken gorunur)
          if (poll.isAnonymous)
            Positioned(
              top: 4,
              right: poll.isConcluded ? 72 : 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_rounded, size: 10, color: Colors.white),
                    const SizedBox(width: 3),
                    Text(
                      'Anonim',
                      style: GoogleFonts.inter(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            left: 4,
            bottom: 4,
            child: resultsAsync.when(
              data: (results) => _buildBadge(results),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(Map<String, Map<String, dynamic>> results) {
    Map<String, dynamic>? r;
    String? topOptionId;
    if (highlightOptionId != null && results.containsKey(highlightOptionId)) {
      r = results[highlightOptionId];
      topOptionId = highlightOptionId;
    } else if (results.isNotEmpty) {
      final sortedEntries = results.entries.toList()
        ..sort((a, b) => (b.value['vote_percentage'] as num).compareTo(a.value['vote_percentage'] as num));
      r = sortedEntries.first.value;
      topOptionId = sortedEntries.first.key;
    }
    if (r == null || topOptionId == null) return const SizedBox.shrink();

    final percentage = (r['vote_percentage'] as num).toDouble();
    PollOption? option;
    for (final o in poll.options) {
      if (o.id == topOptionId) {
        option = o;
        break;
      }
    }

    Color? badgeColor;
    Gradient? badgeGradient;
    
    if (percentage == 50.0) {
      badgeGradient = LinearGradient(
        colors: [
          AppTheme.actionCoral.withValues(alpha: 0.75),
          const Color(0xFF8B5CF6).withValues(alpha: 0.75),
        ],
      );
    } else if (percentage > 0 && option != null) {
      if (option.optionKey == 'A' || option.optionKey == 'YES') {
        badgeColor = AppTheme.actionCoral.withValues(alpha: 0.75);
      } else if (option.optionKey == 'B' || option.optionKey == 'NO') {
        badgeColor = const Color(0xFF8B5CF6).withValues(alpha: 0.75);
      } else {
        badgeColor = Colors.black54;
      }
    } else {
      badgeColor = Colors.black54;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: badgeColor,
        gradient: badgeGradient,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '%${r['vote_percentage']}',
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Grid'de bir ogeye dokununca acilan salt-okunur onizleme: gorsel(ler),
/// soru ve anlik yuzdeler. Profil baglaminda oy verme burada yapilmaz
/// (kendi swayi / zaten oylanmis / favori - hicbirinde yeni oy mantikli degil).
///
/// KRITIK DUZELTME: eskiden burada kendi (kaba, temasiz) mini bir tasarim
/// vardi - koyu modda da acik gri LinearProgressIndicator ve renksiz metin
/// kullaniyordu, bu da ana sayfadaki (Kesfet/Sway) premium sway kartlarinin
/// YANINDA cok sonuk/ilkel kaliyordu. Artik govde tamamen PollPreviewCard'a
/// devredildi - bu da feed'deki AYNI PollResultBars bilesenini kullaniyor,
/// boylece iki ekran arasinda birebir gorsel tutarlilik saglaniyor.
class _PollPreviewSheet extends StatelessWidget {
  const _PollPreviewSheet({required this.poll, this.highlightOptionId});

  final Poll poll;
  final String? highlightOptionId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Instagram tarzi kucuk surukleme tutamaci - sheet'in gercek
              // bir "cekilebilir" pencere oldugunu ima eder.
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppTheme.hairline(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              PollPreviewCard(poll: poll, highlightOptionId: highlightOptionId),
            ],
          ),
        ),
      ),
    );
  }
}
