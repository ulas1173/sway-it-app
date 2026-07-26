import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/categories/category_providers.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/category.dart';
import '../../models/poll.dart';
import '../home/home_page.dart';
import '../swipe/swipe_feed_page.dart';
import 'search_page.dart';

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
              IconButton(
                icon: const Icon(Icons.search, size: 22),
                tooltip: 'Kullanıcı veya sway ara',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SearchPage()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: GestureDetector(
                  // Bu her zaman KENDI avatarimiz - yeni bir sayfa ACMADAN
                  // (Navigator.push yok) dogrudan alt menudeki Profil
                  // sekmesine geciyoruz (bkz. homeTabIndexProvider).
                  onTap: () => ref.read(homeTabIndexProvider.notifier).state = profileTabIndex,
                  child: UserAvatar(userId: supabase.auth.currentUser!.id, radius: 16),
                ),
              ),
            ],
          ),
          body: _DiscoverBody(categories: categories),
        ),
      ),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Kategoriler yüklenemedi: $e'))),
    );
  }
}

/// Kategori kapsul cubugu + secili sekmenin grid'ini bir arada tutan govde.
/// TabBar'in eski nesil alti cizgili gorunumu yerine, secimi TabController
/// ile senkron tutan modern bir kapsul secici kullanir.
class _DiscoverBody extends StatefulWidget {
  const _DiscoverBody({required this.categories});

  final List<AppCategory> categories;

  @override
  State<_DiscoverBody> createState() => _DiscoverBodyState();
}

class _DiscoverBodyState extends State<_DiscoverBody> {
  TabController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.of(context);
    if (controller != _controller) {
      _controller = controller;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return Column(
      children: [
        _CategoryChipsBar(controller: controller, categories: widget.categories),
        Expanded(
          child: TabBarView(
            controller: controller,
            children: [
              const _CategoryGrid(categoryId: null),
              ...widget.categories.map((c) => _CategoryGrid(categoryId: c.id)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Seçili olanın arka planında gradyanlı/vurgu renkli, metni beyaz; seçili
/// olmayanların ise açık gri kapsüllerde durduğu yatay kaydırılabilir
/// kategori seçici. Kaydırma esnasında gecikme ve titreme (glitch) yapmaz;
/// aktif sekmeyi otomatik ekran ortasına kaydırır.
class _CategoryChipsBar extends StatefulWidget {
  const _CategoryChipsBar({required this.controller, required this.categories});

  final TabController controller;
  final List<AppCategory> categories;

  @override
  State<_CategoryChipsBar> createState() => _CategoryChipsBarState();
}

class _CategoryChipsBarState extends State<_CategoryChipsBar> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  int _lastSelectedIndex = -1;

  @override
  void initState() {
    super.initState();
    widget.controller.animation?.addListener(_onAnimationTick);
  }

  @override
  void didUpdateWidget(_CategoryChipsBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.animation?.removeListener(_onAnimationTick);
      widget.controller.animation?.addListener(_onAnimationTick);
    }
  }

  @override
  void dispose() {
    widget.controller.animation?.removeListener(_onAnimationTick);
    _scrollController.dispose();
    super.dispose();
  }

  void _onAnimationTick() {
    final animVal = widget.controller.animation?.value ?? widget.controller.index.toDouble();
    final activeIndex = widget.controller.indexIsChanging
        ? widget.controller.index
        : animVal.round();

    if (activeIndex != _lastSelectedIndex) {
      _lastSelectedIndex = activeIndex;
      _scrollToIndex(activeIndex);
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _scrollToIndex(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key = _keys[index];
      if (key?.currentContext != null && _scrollController.hasClients) {
        Scrollable.ensureVisible(
          key!.currentContext!,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: 0.5,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final labels = ['Tümü', ...widget.categories.map((c) => c.name)];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final animVal = widget.controller.animation?.value ?? widget.controller.index.toDouble();
    final activeIndex = widget.controller.indexIsChanging
        ? widget.controller.index
        : animVal.round();

    return SizedBox(
      height: 52,
      child: ListView.separated(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          _keys[index] ??= GlobalKey();
          final isSelected = activeIndex == index;

          return GestureDetector(
            key: _keys[index],
            onTap: () {
              widget.controller.animateTo(index);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppTheme.primaryBrand, Color(0xFF8B5CF6)],
                      )
                    : null,
                color: isSelected ? null : AppTheme.pillBackground(context),
                borderRadius: BorderRadius.circular(20),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppTheme.primaryBrand.withValues(alpha: 0.28),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                labels[index],
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.75)
                          : const Color(0xFF374151)),
                ),
              ),
            ),
          );
        },
      ),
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
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: true,
      data: (polls) {
        final isEmpty = polls.isEmpty;
        return CustomScrollView(
          // BouncingScrollPhysics ensures the pull effect is rubber-banded like iOS
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SwayRefreshControl(
              onRefresh: () async {
                ref.invalidate(homeFeedProvider(categoryId));
                await ref.read(homeFeedProvider(categoryId).future);
              },
            ),
            if (isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Text(
                    'Bu kategoride henüz sway yok.',
                    style: TextStyle(color: AppTheme.secondaryText(context)),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 3 / 4,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _GridPollCard(poll: polls[index]),
                    childCount: polls.length,
                  ),
                ),
              ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Yüklenemedi: $e')),
    );
  }
}

class PollGrid extends StatelessWidget {
  const PollGrid({super.key, required this.polls, this.onRefresh});

  final List<Poll> polls;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        if (onRefresh != null)
          SwayRefreshControl(onRefresh: onRefresh!),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 3 / 4,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => _GridPollCard(poll: polls[index]),
              childCount: polls.length,
            ),
          ),
        ),
      ],
    );
  }
}

class _GridPollCard extends StatelessWidget {
  const _GridPollCard({required this.poll});

  final Poll poll;

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = poll.options.isNotEmpty ? poll.options.first.imageUrl : null;
    final isAb = poll.pollType == 'ab';

    return Container(
      // softShadow: premium, geniş yayılımlı, yumuşak gölge
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SwipeFeedPage(categoryId: poll.categoryId, initialPollId: poll.id),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // ── Arka plan görseli (letterbox blur) ──────────────────────
                thumbnailUrl != null
                    ? BlurredFitImage(
                        url: thumbnailUrl,
                        placeholder: Container(color: AppTheme.pillBackground(context)),
                      )
                    : Container(color: AppTheme.pillBackground(context)),

                // ── Alt gradient overlay: metin okunabilirliği için ──────────
                // Kartın alt %55'ini kaplayan, siyaha doğru derinleşen gradyan.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    height: 110,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Color(0xCC000000), // %80 siyah — metin rahatça okunur
                        ],
                        stops: [0.0, 1.0],
                      ),
                    ),
                  ),
                ),

                // ── Sağ üst rozet ────────────────────────────────────────────
                // AB swayi: karşılaştırma ikonu | Oylanmış: "Swayledin" etiketi
                Positioned(
                  top: 10,
                  right: 10,
                  child: poll.isVoted
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              colors: [
                                AppTheme.primaryBrand.withValues(alpha: 0.92),
                                const Color(0xFF8B5CF6).withValues(alpha: 0.92),
                              ],
                            ),
                          ),
                          child: Text(
                            '✓ Swayledin',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : isAb
                          ? ClipOval(
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.compare_arrows_rounded,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                ),

                // ── Soru metni: gradient üzerine, sol-alt köşe ───────────────
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Text(
                    poll.question,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                      shadows: const [
                        Shadow(
                          color: Color(0x88000000),
                          blurRadius: 6,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
