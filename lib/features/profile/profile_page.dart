import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/profile/follow_repository.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../../models/poll.dart';
import '../preferences/category_preferences_page.dart';
import 'edit_profile_page.dart';
import 'follow_list_page.dart';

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
                    ref.watch(themeModeProvider) == ThemeMode.dark
                        ? Icons.dark_mode
                        : Icons.light_mode,
                    size: 21,
                  ),
                  tooltip: 'Koyu/Aydınlık mod',
                  onPressed: () {
                    final current = ref.read(themeModeProvider);
                    ref.read(themeModeProvider.notifier).state =
                        current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.tune, size: 21),
                  tooltip: 'İlgi alanların',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CategoryPreferencesPage()),
                  ),
                ),
                // Cikis, yanlislikla dokunulmasi riskli oldugu icin diger
                // ikonlardan gorsel olarak ayristirilsin diye kirmizi ton +
                // hafif bir sol bosluk kullandik.
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    icon: const Icon(Icons.logout, size: 21, color: AppTheme.carmine),
                    tooltip: 'Çıkış yap',
                    onPressed: () => ref.read(authRepositoryProvider).signOut(),
                  ),
                ),
              ]
            : null,
      ),
      // Instagram mantigi: profil (avatar + istatistikler + sekmeler) HER
      // ZAMAN gorunur, kullanici hic anket acmamis olsa bile. Sadece ilgili
      // sekmenin icerigi bos oldugunda o sekme kendi bos-durum mesajini
      // gosterir - tum profil sayfasi gizlenmez.
      body: DefaultTabController(
        length: 3,
        child: _ProfileTabs(userId: targetUserId, isOwnProfile: isOwnProfile),
      ),
    );
  }
}

class _ProfileTabs extends ConsumerWidget {
  const _ProfileTabs({required this.userId, required this.isOwnProfile});

  final String userId;
  final bool isOwnProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;

    // Sayimlar icin ayni provider'lari kullaniyoruz (Riverpod otomatik
    // onbelleklendigi icin sekme icerikleri de bunlari tekrar cekmeyecek,
    // ekstra bir ag istegi olusmaz).
    final createdCount = ref.watch(createdPollsProvider(userId)).valueOrNull?.length;
    final votedCount = ref.watch(voteHistoryProvider(userId)).valueOrNull?.length;
    final favCount = ref.watch(favoritedPollsProvider(userId)).valueOrNull?.length;

    final tabController = DefaultTabController.of(context);

    return Column(
      children: [
        Padding(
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
                OutlinedButton.icon(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Profili Düzenle'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const EditProfilePage()),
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
        _ProfileTabSelector(controller: tabController, isOwnProfile: isOwnProfile),
        const SizedBox(height: 8),
        Expanded(
          child: TabBarView(
            children: [
              _PollGridTab(
                userId: userId,
                mode: _PollListMode.created,
                emptyText: isOwnProfile
                    ? 'Hiç Sway\'in yok.\nİlk anketini paylaşmak için + butonuna dokun.'
                    : 'Hiç Sway\'i yok.',
              ),
              _VoteHistoryGridTab(userId: userId),
              _PollGridTab(
                userId: userId,
                mode: _PollListMode.favorited,
                emptyText: 'Hiç favorisi yok.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Instagram'daki gibi: profil fotografina dokununca tam ekran, yakinlastirilabilir
/// (pinch-to-zoom) bir onizleme acar. Fotograf yoksa (varsayilan ikon
/// gosteriliyorsa) buyutulecek bir sey olmadigi icin hicbir sey yapmaz.
void _openAvatarViewer(BuildContext context, WidgetRef ref, String userId) {
  final avatarUrl = ref.read(profileProvider(userId)).valueOrNull?.avatarUrl;
  if (avatarUrl == null) return;

  Navigator.of(context).push(
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (context, _, __) => _AvatarViewerPage(imageUrl: avatarUrl),
    ),
  );
}

class _AvatarViewerPage extends StatelessWidget {
  const _AvatarViewerPage({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Image.network(imageUrl, fit: BoxFit.contain),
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
    if (_isFollowing == null) return;
    setState(() => _isBusy = true);
    try {
      final currentUserId = supabase.auth.currentUser?.id;
      if (_isFollowing!) {
        await ref.read(followRepositoryProvider).unfollow(widget.userId);
      } else {
        await ref.read(followRepositoryProvider).follow(widget.userId);
      }
      if (mounted) setState(() => _isFollowing = !_isFollowing!);

      // KRITIK DUZELTME: Takipci/Takip Edilen sayaclari (followersCountProvider/
      // followingCountProvider) 'follows' tablosunu realtime olarak izliyor,
      // ancak websocket yayini ag gecikmesine bagli olarak biraz geriden
      // gelebilir (bkz. walletBalanceProvider icin ayni sorunun cozumu -
      // swipe_feed_page.dart). Islem basariyla tamamlaninca HEM hedef
      // kullanicinin takipci sayisini HEM kendi takip edilen sayimizi burada
      // da gecersiz kilarak, realtime yayini beklemeden aninda taze deger
      // gosterilmesini garantiliyoruz.
      ref.invalidate(followersCountProvider(widget.userId));
      if (currentUserId != null) ref.invalidate(followingCountProvider(currentUserId));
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

    return _isFollowing!
        ? OutlinedButton(
            onPressed: _isBusy ? null : _toggle,
            child: const Text('Takip Ediliyor'),
          )
        : FilledButton(
            onPressed: _isBusy ? null : _toggle,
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
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => FollowListPage(userId: userId, mode: FollowListMode.followers),
            ),
          ),
        ),
        const SizedBox(width: 28),
        _FollowStatCounter(
          label: 'Takip Edilen',
          value: followingAsync.valueOrNull,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => FollowListPage(userId: userId, mode: FollowListMode.following),
            ),
          ),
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
  const _ProfileTabSelector({required this.controller, required this.isOwnProfile});

  final TabController controller;
  final bool isOwnProfile;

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
                      Icon(icon, size: 15, color: isSelected ? AppTheme.coral : inactiveColor),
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

/// "Sway'lerim" ve "Favorilerim" sekmeleri icin ortak kare grid gorunumu.
class _PollGridTab extends ConsumerWidget {
  const _PollGridTab({required this.userId, required this.mode, required this.emptyText});

  final String userId;
  final _PollListMode mode;
  final String emptyText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pollsAsync = mode == _PollListMode.created
        ? ref.watch(createdPollsProvider(userId))
        : ref.watch(favoritedPollsProvider(userId));

    return pollsAsync.when(
      data: (polls) {
        if (polls.isEmpty) {
          return Center(
            child: Text(emptyText, style: TextStyle(color: AppTheme.secondaryText(context))),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(2),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
          ),
          itemCount: polls.length,
          itemBuilder: (context, index) => _PollGridItem(poll: polls[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Yüklenemedi: $e')),
    );
  }
}

/// "Swaylediklerim" sekmesi: hangi anketlere ne oy verdigini kare grid'de gosterir.
class _VoteHistoryGridTab extends ConsumerWidget {
  const _VoteHistoryGridTab({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(voteHistoryProvider(userId));

    return historyAsync.when(
      data: (entries) {
        if (entries.isEmpty) {
          return Center(
            child: Text(
              'Henüz sonuçlanmış bir sway yok.',
              style: TextStyle(color: AppTheme.secondaryText(context)),
            ),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(2),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
          ),
          itemCount: entries.length,
          itemBuilder: (context, index) => _PollGridItem(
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
        builder: (_) => _PollPreviewSheet(poll: poll),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          thumbnailUrl != null
              ? Image.network(thumbnailUrl, fit: BoxFit.cover)
              : Container(color: AppTheme.pillBackground(context)),
          if (poll.pollType == 'ab')
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                child: const Icon(Icons.compare_arrows, size: 12, color: Colors.white),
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
    if (highlightOptionId != null && results.containsKey(highlightOptionId)) {
      r = results[highlightOptionId];
    } else if (results.isNotEmpty) {
      final sorted = results.values.toList()
        ..sort((a, b) => (b['vote_percentage'] as num).compareTo(a['vote_percentage'] as num));
      r = sorted.first;
    }
    if (r == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black54,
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
/// (kendi anketi / zaten oylanmis / favori - hicbirinde yeni oy mantikli degil).
class _PollPreviewSheet extends ConsumerWidget {
  const _PollPreviewSheet({required this.poll});

  final Poll poll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(pollResultsProvider(poll.id));
    final votableOptions = poll.options
        .where((o) => o.optionKey == 'A' || o.optionKey == 'B' || o.optionKey == 'YES');

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(poll.question,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: Row(
                children: votableOptions
                    .map((o) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: o.imageUrl != null
                                  ? Image.network(o.imageUrl!, fit: BoxFit.cover)
                                  : Container(color: AppTheme.pillBackground(context)),
                            ),
                          ),
                        ))
                    .toList(),
              ),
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
                            style: const TextStyle(fontWeight: FontWeight.w600)),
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
              error: (_, _) => const Text('Sonuçlar yüklenemedi'),
            ),
          ],
        ),
      ),
    );
  }
}
