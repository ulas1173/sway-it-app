import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/polls/favorite_repository.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/polls/poll_providers.dart';
import '../../core/polls/swipe_feed_provider.dart';
import '../../core/polls/hidden_poll_repository.dart';
import '../../core/polls/skip_repository.dart';
import '../../core/polls/vote_repository.dart';
import '../../core/profile/block_repository.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../core/wallet/wallet_providers.dart';
import '../../models/poll.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';

/// Sway (Tinder tarzi swipe) ekrani.
///
/// Iki modda calisir:
/// - Genel mod (categoryId == null): alt gezinme cubugundaki "Sway" sekmesi
///   buradan acilir, get_swipe_feed() ile "senin icin" siralanmis genel akis.
/// - Kategori modu (categoryId != null): Kesfet gridinden bir swaye
///   dokunulunca acilir, SADECE o kategoriden swayleri (tiklanan sway ilk
///   sirada) gostererek kesintisiz bir devamlilik saglar.
class SwipeFeedPage extends ConsumerStatefulWidget {
  const SwipeFeedPage({super.key, this.categoryId, this.initialPollId, this.followingOnly = false});

  final String? categoryId;
  final String? initialPollId;

  /// true ise sadece takip edilen kullanicilarin swaylerini gosterir - ayni
  /// swipe deste arayuzu, farkli veri kaynagi.
  final bool followingOnly;

  @override
  ConsumerState<SwipeFeedPage> createState() => _SwipeFeedPageState();
}

class _SwipeFeedPageState extends ConsumerState<SwipeFeedPage> {
  // Kategori modunda feed bir Provider'da degil, dogrudan bir Future'da
  // tutuluyor (kart tiklanan swaye gore siralanmasi gerektigi icin) - bu
  // yuzden "Yenile" butonu icin bu future'i yeniden olusturup setState ile
  // tetikliyoruz.
  Future<List<Poll>>? _categoryFuture;

  @override
  void initState() {
    super.initState();
    if (widget.categoryId != null) {
      _categoryFuture = fetchCategoryScopedSwipeFeed(
        categoryId: widget.categoryId!,
        initialPollId: widget.initialPollId,
      );
    }
  }

  Future<void> _refresh() async {
    if (widget.followingOnly) {
      ref.invalidate(followingFeedProvider);
      // Yeni verinin gelmesini bekle (RefreshIndicator spinnerı buna göre durur)
      await ref.read(followingFeedProvider.future);
    } else if (widget.categoryId == null) {
      ref.invalidate(swipeFeedProvider);
      await ref.read(swipeFeedProvider.future);
    } else {
      // Kategori modu: future'ı yenile ve tamamlanmasını bekle
      final newFuture = fetchCategoryScopedSwipeFeed(
        categoryId: widget.categoryId!,
        initialPollId: widget.initialPollId,
      );
      setState(() => _categoryFuture = newFuture);
      await newFuture;
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoryId = widget.categoryId;
    final followingOnly = widget.followingOnly;

    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leadingWidth: canPop ? 144 : 96,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canPop)
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                padding: const EdgeInsets.only(left: 12, right: 4),
                constraints: const BoxConstraints(),
                onPressed: () => Navigator.of(context).pop(),
              )
            else
              const SizedBox(width: 8),
            const Flexible(child: CoinBalanceChip()),
          ],
        ),
        title: followingOnly
            ? const Text('Takip Ettiklerim')
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SwayLogo(),
                  const SizedBox(width: 8),
                  Text(
                    'SwayIt.',
                    style: Theme.of(context).appBarTheme.titleTextStyle,
                  ),
                ],
              ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: GestureDetector(
              // Bu her zaman KENDI avatarimiz - yeni bir sayfa ACMADAN
              // (Navigator.push yok) dogrudan alt menudeki Profil sekmesine
              // geciyoruz (bkz. homeTabIndexProvider).
              onTap: () => ref.read(homeTabIndexProvider.notifier).state = profileTabIndex,
              child: UserAvatar(userId: supabase.auth.currentUser!.id, radius: 16),
            ),
          ),
        ],
      ),
      body: followingOnly
          ? ref.watch(followingFeedProvider).when(
                skipLoadingOnRefresh: true,
                skipLoadingOnReload: true,
                data: (polls) => _SwipeBody(
                  polls: polls,
                  emptyMessage: 'Yeni sway\'ler aranıyor...',
                  onRefresh: _refresh,
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Sway\'ler yüklenemedi: $e')),
              )
          : categoryId == null
              ? ref.watch(swipeFeedProvider).when(
                    skipLoadingOnRefresh: true,
                    skipLoadingOnReload: true,
                    data: (polls) => _SwipeBody(polls: polls, onRefresh: _refresh),
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Sway\'ler yüklenemedi: $e')),
                  )
              : FutureBuilder<List<Poll>>(
                  future: _categoryFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('Sway\'ler yüklenemedi: ${snapshot.error}'));
                    }
                    return _SwipeBody(polls: snapshot.data ?? const [], onRefresh: _refresh);
                  },
                ),
    );
  }
}

class _SwipeBody extends ConsumerWidget {
  const _SwipeBody({required this.polls, required this.onRefresh, this.emptyMessage});

  final List<Poll> polls;
  final String? emptyMessage;

  /// onRefresh, RefreshIndicator'ın beklediği `Future<void>` dönen callback'tir.
  /// Spinner, Future tamamlanana kadar (provider invalidate + fetch biter) döner.
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (polls.isEmpty) {
      return CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SwayRefreshControl(onRefresh: onRefresh),
          SliverFillRemaining(
            hasScrollBody: false,
            child: _AutoRefreshEmptyState(
              onRefresh: () => onRefresh(),
              message: emptyMessage ?? 'Yeni sway\'ler aranıyor...',
            ),
          ),
        ],
      );
    }

    return _SwipeDeck(
      initialPolls: polls,
      onRefresh: () => onRefresh(),
      onVote: (poll, optionId) async {
        final isOwnSway = poll.authorId == supabase.auth.currentUser?.id;
        if (poll.isVoted || poll.isConcluded || isOwnSway) return;
        await ref.read(voteRepositoryProvider).castVote(pollId: poll.id, optionId: optionId);
        
        final userId = supabase.auth.currentUser?.id;
        if (userId != null) {
          ref.invalidate(voteHistoryProvider(userId));
          ref.invalidate(favoritedPollsProvider(userId));
          ref.invalidate(createdPollsProvider(userId));
        }
        ref.invalidate(pollResultsProvider(poll.id));
        ref.invalidate(walletBalanceProvider);
      },
      onUndo: (pollId) async {
        await ref.read(voteRepositoryProvider).undoVote(pollId: pollId);
        ref.invalidate(pollResultsProvider(pollId));
        final userId = supabase.auth.currentUser?.id;
        if (userId != null) {
          ref.invalidate(voteHistoryProvider(userId));
          ref.invalidate(favoritedPollsProvider(userId));
          ref.invalidate(createdPollsProvider(userId));
        }
        ref.invalidate(walletBalanceProvider);
      },
      // Kullanıcı bir anketi yukarı kaydırarak pas geçtiğinde kaydedilir.
      // Fire-and-forget: UI bloklanmaz, ağ hatası tolere edilir.
      onSkip: (pollId) async {
        await ref.read(skipRepositoryProvider).skipPoll(pollId);
      },
    );
  }
}

class _SwipeDeck extends ConsumerStatefulWidget {
  const _SwipeDeck({
    required this.initialPolls,
    required this.onVote,
    required this.onUndo,
    required this.onSkip,
    required this.onRefresh,
  });

  final List<Poll> initialPolls;
  final Future<void> Function(Poll poll, String optionId) onVote;
  final Future<void> Function(String pollId) onUndo;
  /// Kullanıcı bir anketi yukarı kaydırarak pas geçtiğinde çağrılır.
  final Future<void> Function(String pollId) onSkip;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_SwipeDeck> createState() => _SwipeDeckState();
}

/// Geri Al yiginindaki tek bir kayit: hangi sway ne yone (A/B ya da
/// Evet/Hayır) oylanmıştı ya da pas mı geçilmişti.
class _VoteHistoryEntry {
  const _VoteHistoryEntry({
    required this.poll,
    required this.wasRight,
    this.wasSkipped = false,
  });

  final Poll poll;
  final bool wasRight;
  /// true ise oy verilmedi, kart yukarı kaydırılarak pas geçildi.
  final bool wasSkipped;
}

class _SwipeDeckState extends ConsumerState<_SwipeDeck> with SingleTickerProviderStateMixin {
  late final List<Poll> _polls = List.of(widget.initialPolls);
  int _index = 0;
  Offset _dragOffset = Offset.zero;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )
    ..addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      if (_isFlingingAway) {
        // Skip mi yoksa oy mu tamamlanıyor?
        if (_pendingSkip) {
          _pendingSkip = false;
          _completeSkip();
        } else {
          _completeSwipe();
        }
      } else {
        setState(() {
          _dragOffset = Offset.zero;
          _isAnimatingPosition = false;
        });
      }
    });

  Animation<Offset>? _flyAnimation;
  bool _isFlingingAway = false;
  bool _isAnimatingPosition = false;
  bool _pendingIsRight = false;

  /// true ise animasyon tamamlandığında oy değil pas geçme işlemi yapılır.
  bool _pendingSkip = false;

  // --- Eksen kilitleme: ilk 15px hareketten sonra yatay/dikey kilitlenir ---
  /// null = henüz kilitlenmedi, kilitlendikten sonra jest boyunca sabit kalır.
  Axis? _lockedAxis;
  /// Jestin başından itibaren biriken toplam sürükleme (eksen tespiti için).
  Offset _totalDrag = Offset.zero;

  /// Geri al (undo) istegi devam ederken true olur. Bu bayrak olmadan,
  /// undo'nun ag istegi beklerken kullanici mevcut (henuz geri alinmamis)
  /// karti kaydirabilir; undo tamamlandiginda `_index` zaten ilerlemis olur
  /// ve geri getirilen sway YANLIS/beklenmeyen bir konuma yazilir - bu da
  /// destede bir swayin kaybolmasina ya da tekrar oylanabilir gibi
  /// gorunmesine yol acabilir. Undo suresince kaydirmayi kilitleyerek bu
  /// yaris durumunu (race condition) engelliyoruz.
  bool _isUndoing = false;

  /// Bu oturumda oylanan veya pas geçilen tum kartlarin gecmisi (yigin/stack).
  /// Geri Al butonuna basildiginda en sondan geriye, istenildigi kadar
  /// (tum destenin basina kadar) geri donulebilmesi icin liste tutulur.
  final List<_VoteHistoryEntry> _voteHistory = [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static const double _kVoteThresholdDx = 120.0;
  static const double _kSkipThresholdDy = -100.0;
  static const double _kAxisLockDistance = 15.0;

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isAnimatingPosition || _isUndoing) return;

    _totalDrag += details.delta;

    // İlk 15px hareketten sonra baskın ekseni kilitle
    if (_lockedAxis == null && _totalDrag.distance > _kAxisLockDistance) {
      _lockedAxis = _totalDrag.dx.abs() > _totalDrag.dy.abs()
          ? Axis.horizontal
          : Axis.vertical;
    }

    // Kilitli eksene göre sadece o bileşeni uygula
    final delta = switch (_lockedAxis) {
      Axis.horizontal => Offset(details.delta.dx, 0),
      Axis.vertical   => Offset(0, details.delta.dy),
      null            => details.delta,
    };

    setState(() => _dragOffset += delta);
  }

  void _onPanEnd(DragEndDetails details) {
    final axis = _lockedAxis;
    // Bir sonraki jest için sıfırla
    _lockedAxis = null;
    _totalDrag = Offset.zero;

    if (axis == Axis.horizontal && _dragOffset.dx.abs() > _kVoteThresholdDx) {
      _flingAway(toRight: _dragOffset.dx > 0);
    } else if (axis == Axis.vertical && _dragOffset.dy < _kSkipThresholdDy) {
      _flingUpAndSkip();
    } else {
      _snapBack();
    }
  }

  void _snapBack() {
    _isFlingingAway = false;
    _isAnimatingPosition = true;
    _flyAnimation = Tween<Offset>(begin: _dragOffset, end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward(from: 0);
  }

  void _flingAway({required bool toRight}) {
    if (_index >= _polls.length || _isAnimatingPosition || _isUndoing) return;
    final screenWidth = MediaQuery.of(context).size.width;
    final end = Offset(toRight ? screenWidth * 1.5 : -screenWidth * 1.5, _dragOffset.dy);
    _isFlingingAway = true;
    _isAnimatingPosition = true;
    _pendingIsRight = toRight;
    _flyAnimation = Tween<Offset>(begin: _dragOffset, end: end)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));
    _controller.forward(from: 0);
  }

  /// Kartı ekranın üstüne fırlatır; animasyon bitince [_completeSkip] tetiklenir.
  void _flingUpAndSkip() {
    if (_index >= _polls.length || _isAnimatingPosition || _isUndoing) return;
    final screenHeight = MediaQuery.of(context).size.height;
    // Kartı yukarı ve hafifçe yatay konumuna (küçük dx drift) fırlat
    final end = Offset(_dragOffset.dx * 0.3, -screenHeight * 1.3);
    _isFlingingAway = true;
    _isAnimatingPosition = true;
    _pendingSkip = true;
    _flyAnimation = Tween<Offset>(begin: _dragOffset, end: end)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));
    _controller.forward(from: 0);
  }

  PollOption? _resolveOption(Poll poll, bool isRight) {
    if (poll.pollType == 'ab') {
      return isRight ? poll.optionB : poll.optionA;
    }
    return isRight ? poll.optionYes : poll.optionNo;
  }

  Future<void> _completeSwipe() async {
    final poll = _polls[_index];
    // _pendingIsRight await'ten sonra degisebilir (kullanici hemen yeni bir
    // kart kaydirirsa); yerel kopya alarak yaris durumunu onluyoruz.
    final isRight = _pendingIsRight;

    final isOwnSway = poll.authorId == supabase.auth.currentUser?.id;
    // P0001: oylanmis, sonuclanmis veya KENDI swayinde oy API'sine HIC gitme;
    // karti sadece gec (kullanici sonuclari gorup sonraki swaye gecer).
    if (poll.isVoted || poll.isConcluded || isOwnSway) {
      setState(() {
        _index++;
        _dragOffset = Offset.zero;
        _isFlingingAway = false;
        _isAnimatingPosition = false;
      });
      return;
    }

    final option = _resolveOption(poll, isRight);

    setState(() {
      _index++;
      _dragOffset = Offset.zero;
      _isFlingingAway = false;
      _isAnimatingPosition = false;
      // Geri al butonu ag istegini beklemeden hemen aktiflessin; oy kaydi
      // basarisiz olsa bile geri alma islemi zararsizdir (silinecek oy yoksa
      // sadece kart geri getirilir). Yigina eklenerek art arda geri alma
      // (birden fazla kart) desteklenir.
      _voteHistory.add(_VoteHistoryEntry(poll: poll, wasRight: isRight));
    });

    if (option == null) return;

    try {
      await widget.onVote(poll, option.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Oy kaydedilemedi: $e')));
      }
    }
  }

  /// Pas geçme animasyonu tamamlandığında çağrılır.
  /// Kartı desteden çıkarır, stack'e ekler ve backend'e fire-and-forget yazar.
  void _completeSkip() {
    final poll = _polls[_index];

    setState(() {
      _index++;
      _dragOffset = Offset.zero;
      _isFlingingAway = false;
      _isAnimatingPosition = false;
      // Geri al butonu hemen aktif olsun; backend yazımı asenkron
      _voteHistory.add(_VoteHistoryEntry(
        poll: poll,
        wasRight: false,
        wasSkipped: true,
      ));
    });

    // Fire-and-forget: UI bloklanmaz, hata tolere edilir
    unawaited(widget.onSkip(poll.id));
  }

  Future<void> _handleUndo() async {
    // Kart hala hareket ederken (kaydiriliyor/geri geliyor) yeni bir geri al
    // isteminin animasyonu bozmasini onlemek icin bekletiyoruz.
    if (_isAnimatingPosition || _isUndoing || _voteHistory.isEmpty || _index == 0) return;
    final entry = _voteHistory.removeLast();
    // KRITIK DUZELTME: undo'nun ag istegi tamamlanana kadar kaydirmayi
    // kilitliyoruz (bkz. _isUndoing tanimindaki not) - aksi halde kullanici
    // bu bekleme sirasinda mevcut karti kaydirabilir, `_index` ilerler ve
    // undo tamamlaninca `_polls[_index]` yanlis (senkronize olmamis) bir
    // konuma yazilir; bu da bir swayin destede kaybolmasina ya da tutarsiz
    // bir oy durumuna yol acabilir.
    setState(() => _isUndoing = true);

    try {
      if (entry.wasSkipped) {
        // Skip geri alınıyor: backend'den kaydı sil
        await ref.read(skipRepositoryProvider).cancelSkip(entry.poll.id);
      } else {
        // Oy geri alınıyor: mevcut logic değişmez
        await widget.onUndo(entry.poll.id);
      }
      if (!mounted) return;

      final screenWidth = MediaQuery.of(context).size.width;
      final screenHeight = MediaQuery.of(context).size.height;

      // Skip: kart yukarıdan aşağı iner. Oy: kart yandan gelir.
      final startOffset = entry.wasSkipped
          ? Offset(0, -screenHeight * 1.3)
          : Offset(entry.wasRight ? screenWidth * 1.5 : -screenWidth * 1.5, 0);

      setState(() {
        _index--;
        _polls[_index] = entry.poll;
        _dragOffset = startOffset;
        _isUndoing = false;
      });

      // Kart, gittiği yönden geri kayarak merkeze dönsün.
      _isFlingingAway = false;
      _isAnimatingPosition = true;
      _flyAnimation = Tween<Offset>(begin: startOffset, end: Offset.zero)
          .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
      _controller.forward(from: 0);
    } catch (e) {
      // Basarisiz olursa gecmise geri koyup kullanicinin tekrar deneyebilmesini sagla.
      _voteHistory.add(entry);
      if (mounted) {
        setState(() => _isUndoing = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Geri alınamadı: $e')));
      }
    }
  }

  bool _isTogglingFavorite = false;

  Future<void> _toggleFavorite(int pollIndex) async {
    if (_isTogglingFavorite) return;
    _isTogglingFavorite = true;

    try {
      final poll = _polls[pollIndex];
      
      // Merkezi provider'dan taze degeri oku
      final favoritedIds = ref.read(favoritedPollIdsProvider).valueOrNull;
      final isFavorited = favoritedIds != null ? favoritedIds.contains(poll.id) : poll.isFavorited;

      if (isFavorited) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppTheme.surfaceCard(context),
            surfaceTintColor: Colors.transparent,
            title: const Text('Favorilerden çıkar'),
            content: const Text('Bu swayi favorilerinizden çıkarmak istediğinize emin misiniz?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'Vazgeç',
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white70
                        : Colors.black54,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('Çıkar', style: TextStyle(color: AppTheme.actionCoral)),
              ),
            ],
          ),
        );
        if (confirm != true) return;
      }

      final optimisticValue = !isFavorited;
      setState(() => _polls[pollIndex] = poll.copyWithFavorited(optimisticValue));

      try {
        await ref.read(favoritedPollIdsProvider.notifier).toggleFavorite(
          poll.id,
          optimisticValue: optimisticValue,
        );
        final userId = supabase.auth.currentUser?.id;
        if (userId != null) {
          ref.invalidate(favoritedPollsProvider(userId));
        }
      } catch (e) {
        if (mounted) {
          setState(() => _polls[pollIndex] = poll.copyWithFavorited(!optimisticValue));
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Favori güncellenemedi: $e')));
        }
      }
    } finally {
      if (mounted) {
        _isTogglingFavorite = false;
      }
    }
  }

  bool _isDeletingPoll = false;

  /// Kendi sway'ini siler: onay diyalogu gosterir, kullanici onayli ise
  /// soft-delete yapar ve ilgili feed provider'larini gecersiz kilar.
  Future<void> _handleDeletePoll(Poll poll) async {
    if (_isDeletingPoll) return;

    // 1. Onay diyalogu
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppConfirmDialog(
        icon: Icons.delete_outline,
        title: 'Sway\'i Sil',
        message: 'Bu sway\'i sildiğinizde geri alamazsınız, oylar ve yorumlar da kaybolur. Emin misiniz?',
        confirmLabel: 'Sil',
        accentColor: AppTheme.actionCoral,
      ),
    );
    if (confirmed != true || !mounted) return;

    _isDeletingPoll = true;
    try {
      await ref.read(pollRepositoryProvider).deletePoll(poll.id);
      if (!mounted) return;

      // Diğer feed provider'larını güncelle (Home Feed grid, Profil vs.)
      ref.invalidate(homeFeedProvider);
      ref.invalidate(followingFeedProvider);
      final userId = supabase.auth.currentUser?.id;
      if (userId != null) {
        ref.invalidate(createdPollsProvider(userId));
        ref.invalidate(favoritedPollsProvider(userId));
        ref.invalidate(voteHistoryProvider(userId));
      }

      final navigator = Navigator.of(context);
      final scaffoldMessenger = ScaffoldMessenger.of(context);
      final canPop = navigator.canPop();

      if (canPop) {
        // Keşfet'ten veya alt bir sayfadan basılıp gelindiyse: geldiğimiz sayfaya geri dön!
        navigator.pop();
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Sway silindi.', style: GoogleFonts.inter(fontSize: 14)),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        return;
      }

      // Ana Sway sekmesinde (canPop == false) isek:
      // Kartı sağa animasyonla fırlatıp desteden temizle.
      _flingAway(toRight: true);

      // Fling animasyonu tamamlandıktan sonra (220ms) kartı desteden çıkar
      Future.delayed(const Duration(milliseconds: 220), () {
        if (!mounted) return;
        setState(() {
          _polls.removeWhere((p) => p.id == poll.id);
          if (_index >= _polls.length && _index > 0) {
            _index = _polls.length - 1;
          }
        });
      });

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Sway silindi.', style: GoogleFonts.inter(fontSize: 14)),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Sway silinemedi: $e')));
      }
    } finally {
      if (mounted) _isDeletingPoll = false;
    }
  }

  bool _isHidingPoll = false;

  Future<void> _handleHidePoll(Poll poll) async {
    if (_isHidingPoll) return;
    _isHidingPoll = true;
    try {
      await ref.read(hiddenPollRepositoryProvider).hidePoll(poll.id);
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
      
      final canPop = Navigator.of(context).canPop();
      if (canPop) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sway gizlendi.')));
        return;
      }

      final pollIndex = _polls.indexWhere((p) => p.id == poll.id);
      if (pollIndex != -1) {
        setState(() {
          _polls[pollIndex] = poll.copyWithVote(isVoted: true);
        });
        _flingAway(toRight: false);
        Future.delayed(const Duration(milliseconds: 220), () {
          if (!mounted) return;
          setState(() {
            _polls.removeWhere((p) => p.id == poll.id);
            if (_index >= _polls.length && _index > 0) {
              _index = _polls.length - 1;
            }
          });
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sway gizlendi.')));
    } finally {
      if (mounted) _isHidingPoll = false;
    }
  }

  bool _isBlockingUser = false;

  Future<void> _handleBlockUser(Poll poll) async {
    if (_isBlockingUser || poll.authorUsername == null) return;

    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    bool isBlocking = false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AppConfirmDialog(
            icon: Icons.block,
            title: 'Kullanıcıyı Engelle',
            message: '@${poll.authorUsername} adlı kullanıcıyı engellemek istediğinize emin misiniz? Bu kullanıcının sway\'lerini bir daha görmeyeceksiniz ve o da sizinkileri göremeyecek.',
            confirmLabel: 'Engelle',
            accentColor: AppTheme.actionCoral,
            isLoading: isBlocking,
            onConfirm: () async {
              setState(() => isBlocking = true);
              try {
                await ref.read(blockRepositoryProvider).block(poll.authorId);
                if (context.mounted) Navigator.of(ctx).pop(true);
              } catch (e) {
                setState(() => isBlocking = false);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Engellenemedi: $e')));
                }
              }
            },
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;

    _isBlockingUser = true;
    try {
      ref.invalidate(homeFeedProvider);
      ref.invalidate(followingFeedProvider);

      final canPop = navigator.canPop();
      if (canPop) {
        navigator.pop();
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Kullanıcı engellendi.', style: GoogleFonts.inter(fontSize: 14)),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        return;
      }

      // Fake vote so we can fling away without triggering the real vote API
      final pollIndex = _polls.indexWhere((p) => p.id == poll.id);
      if (pollIndex != -1) {
        setState(() {
          _polls[pollIndex] = poll.copyWithVote(isVoted: true);
        });
        _flingAway(toRight: false);

        Future.delayed(const Duration(milliseconds: 220), () {
          if (!mounted) return;
          setState(() {
            _polls.removeWhere((p) => p.authorId == poll.authorId);
            if (_index >= _polls.length && _index > 0) {
              _index = _polls.length - 1;
            }
          });
        });
      }

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Kullanıcı engellendi.', style: GoogleFonts.inter(fontSize: 14)),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } finally {
      if (mounted) _isBlockingUser = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_index >= _polls.length) {
      return Column(
        children: [
          Expanded(
            child: _AutoRefreshEmptyState(
              onRefresh: () => widget.onRefresh(),
              message: 'Yeni sway\'ler aranıyor...',
            ),
          ),
        ],
      );
    }

    final rawPoll = _polls[_index];
    final favoritedIds = ref.watch(favoritedPollIdsProvider).valueOrNull;
    
    final isFavorited = favoritedIds?.contains(rawPoll.id) ?? rawPoll.isFavorited;
    final poll = rawPoll.copyWithFavorited(isFavorited);
    
    final rawNextPoll = _index + 1 < _polls.length ? _polls[_index + 1] : null;
    final nextPoll = rawNextPoll?.copyWithFavorited(
      favoritedIds?.contains(rawNextPoll.id) ?? rawNextPoll.isFavorited,
    );

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (layoutContext, constraints) {
              final cardWidth = constraints.maxWidth - 16;
              final cardHeight = constraints.maxHeight - 8;

              return Center(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final currentOffset = _isAnimatingPosition && _flyAnimation != null
                        ? _flyAnimation!.value
                        : _dragOffset;
                    final angle = currentOffset.dx / 300;

                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        if (nextPoll != null)
                          Transform.scale(
                            scale: 0.95,
                            child: _PollCard(
                              poll: nextPoll,
                              dragOffset: Offset.zero,
                              width: cardWidth,
                              height: cardHeight,
                              isDark: isDark,
                              onHide: nextPoll.authorId != supabase.auth.currentUser?.id
                                  ? () => _handleHidePoll(nextPoll)
                                  : null,
                            ),
                          ),
                        // "cansiz"/tepkisiz kalmasini) garanti ediyoruz.
                        // DIKKAT: IgnorePointer kullanmak KARTIN ICINDEKI
                        // diger butonlari (profil, favori) da bozdugu icin,
                        // sadece onPan event'lerini null yapiyoruz.
                         GestureDetector(
                          onPanUpdate: (poll.isVoted || poll.isConcluded || poll.authorId == supabase.auth.currentUser?.id) ? null : _onPanUpdate,
                          onPanEnd: (poll.isVoted || poll.isConcluded || poll.authorId == supabase.auth.currentUser?.id) ? null : _onPanEnd,
                          child: Transform.translate(
                             offset: currentOffset,
                             child: Transform.rotate(
                               angle: angle,
                               child: _PollCard(
                                 poll: poll,
                                 dragOffset: currentOffset,
                                 width: cardWidth,
                                 height: cardHeight,
                                 isDark: isDark,
                                 onDelete: poll.authorId == supabase.auth.currentUser?.id
                                     ? () => _handleDeletePoll(poll)
                                     : null,
                                 onBlock: poll.authorId != supabase.auth.currentUser?.id && poll.authorUsername != null
                                     ? () => _handleBlockUser(poll)
                                     : null,
                                 onHide: poll.authorId != supabase.auth.currentUser?.id
                                     ? () => _handleHidePoll(poll)
                                     : null,
                               ),
                             ),
                           ),
                         ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
        // KRITIK DUZELTME: kartla oylama cubugu arasindaki bosluk ve
        // cubugun kendi alt bosluğu fazla genisti, bu da A/B/kalp
        // butonlarini ekranin cok altina itiyordu. Bosluk azaltilarak
        // butonlar gorsellere ve kartin merkezine daha yakinlastirildi.
        const SizedBox(height: 10),
        _buildActionBar(poll, _index, isDark),
      ],
    );
  }

  /// Alt buton cubugu: Geri Al (beyaz/gri) / A (mercan cerceveli) /
  /// B (mavi cerceveli) / Favori (dolu nane yesili kalp). Tekli (Evet/Hayir)
  /// swaylerde A/B yerine X/Check ikonlari kullanilir.
  ///
  /// Kart zaten oylanmissa (Poll.isVoted): standart A/B oylama butonlari
  /// tamamen gizlenir, yerine animasyonlu sonuc cubuklari gelir - kullanici
  /// tekrar oy veremez, sadece sonuclari gorur.
  Widget _buildActionBar(Poll poll, int pollIndex, bool isDark) {
    // KRITIK DUZELTME: favori durumu artik dogrudan Poll.isFavorited'dan
    // okunuyor - bu alan Supabase'den feed cekilirken ONCEDEN dogru
    // isaretlendigi icin (bkz. swipe_feed_provider.dart), kalp butonu
    // ekrana ilk geldiginde ASLA yanlislikla "bos" gorunmez.
    final isFavorited = poll.isFavorited;
    final isAb = poll.pollType == 'ab';
    final isOwnSway = poll.authorId == supabase.auth.currentUser?.id;

    // Oylanmis, sonuclanmis veya kendi swaylerinde A/B butonlari gizlenir; tekrar
    // oy / kaydirma yolu acik birakilmaz (P0001).
    if (poll.isVoted || poll.isConcluded || isOwnSway) {
      // Kalp butonu ve "Toplam X Oy" yazisi artik sonuc cubuklarinin
      // YANINDA degil, aralarinda/merkezinde - simetrik ve estetik bir
      // duzen icin bu kompozisyonun tamami PollResultBars'a devredildi.
      // KRITIK DUZELTME: alt bosluk (18 -> 6) azaltilarak butonlar ekranin
      // altina yapismak yerine kartin merkezine daha yakin duruyor.
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PollResultBars(
              poll: poll,
              isFavorited: isFavorited,
              onToggleFavorite: () => _toggleFavorite(pollIndex),
            ),
            // BottomNavigationBar / FAB ile ust uste binmeyi onlemek icin.
            const SizedBox(height: 40),
          ],
        ),
      );
    }

    // KRITIK DUZELTME: alt bosluk (18 -> 6) azaltilarak A/B/kalp/geri-al
    // butonlari ekranin cok asagisina itilmis gibi durmak yerine gorsellere
    // ve kartin merkezine daha yakin bir konuma tasindi.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _CircleIconButton(
                icon: Icons.refresh,
                color: AppTheme.actionUndo,
                size: 48,
                iconSize: 24,
                // Animasyon süresince de devre dışı (race condition önlemi)
                onTap: _voteHistory.isNotEmpty && !_isUndoing && !_isAnimatingPosition
                    ? _handleUndo
                    : null,
              ),
              const SizedBox(width: 16),
              isAb
                  ? _LetterButton(
                      letter: 'A',
                      color: AppTheme.actionCoral,
                      onTap: () {
                        if (poll.isVoted || poll.isConcluded) return;
                        _flingAway(toRight: false);
                      },
                    )
                  : _CircleIconButton(
                      icon: Icons.close,
                      color: Colors.red,
                      onTap: () {
                        if (poll.isVoted || poll.isConcluded) return;
                        _flingAway(toRight: false);
                      },
                    ),
              const SizedBox(width: 16),
              isAb
                  ? _LetterButton(
                      letter: 'B',
                      color: AppTheme.actionSky,
                      onTap: () {
                        if (poll.isVoted || poll.isConcluded) return;
                        _flingAway(toRight: true);
                      },
                    )
                  : _CircleIconButton(
                      icon: Icons.check,
                      color: Colors.blue,
                      onTap: () {
                        if (poll.isVoted || poll.isConcluded) return;
                        _flingAway(toRight: true);
                      },
                    ),
              const SizedBox(width: 16),
              _FavoriteHeartButton(
                isFavorited: isFavorited,
                size: 48,
                onTap: () => _toggleFavorite(pollIndex),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Kayip "Toplam X Oy" yazisi geri eklendi: buton grubunun HEMEN
          // ALTINDA, gri renkte ve okunakli boyutta.
          _PreVoteTotalText(pollId: poll.id),
          // BottomNavigationBar / FAB ile ust uste binmeyi onlemek icin.
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}


/// A / B icin ON-OY (oy verilmeden onceki) buton tasarimi: tam daire
/// (BoxShape.circle), esit genislik/yukseklik (60x60), KENARLIK (border)
/// YOK. Zemin renginde SEFFAFLIK (opacity) YOK - koyu modda luks gri
/// (AppTheme.darkCardElevated / 0xFF2C2C2E), aydinlik modda tam beyaz.
/// Harf, kendi orijinal canli renginde (kirmizi/mavi) ve kalin (bold).
class _LetterButton extends StatelessWidget {
  const _LetterButton({required this.letter, required this.color, required this.onTap});

  final String letter;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // Aydinlik: tam beyaz. Karanlik: luks koyu gri. Opacity/border YOK.
        color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
        boxShadow: AppTheme.softShadow,
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Text(
              letter,
              style: GoogleFonts.inter(color: color, fontWeight: FontWeight.bold, fontSize: 22),
            ),
          ),
        ),
      ),
    );
  }
}

/// Evet / Hayir icin ON-OY butonu: A/B ile AYNI daire zemin (beyaz/koyu gri,
/// kenarliksiz), icerik olarak harf degil Icon kullanir.
class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.size = 60,
    this.iconSize = 32,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEnabled = onTap != null;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
        boxShadow: AppTheme.softShadow,
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Icon(
              icon,
              color: isEnabled ? color : AppTheme.secondaryText(context).withValues(alpha: 0.5),
              size: iconSize,
            ),
          ),
        ),
      ),
    );
  }
}

/// Sway kartı: beyaz zemin, ust kisimda yazar+zaman, altinda soru, altinda
/// A/B icin alt alta gorseller (aralarinda VS rozeti) ya da tekli sway icin
/// tam gorsel. Prototipteki "Twitter tarzi post karti" gorunumune uygun.
/// Test/seed amacli sistem anketlerinin sahibi olan "Sway" test hesabinin
/// kullanici adi (bkz. scripts/seed_polls.dart _swayUsername). Bu hesabin
/// anketlerinde avatar/kullanici adina dokunuldugunda profile GIDILMEZ -
/// gercek bir kullanici olmadigi icin profil sayfasi anlamsiz olur.
const _systemPollAuthorUsername = 'sway';

class _PollCard extends ConsumerWidget {
  const _PollCard({
    required this.poll,
    required this.dragOffset,
    required this.width,
    required this.height,
    required this.isDark,
    this.onDelete,
    this.onBlock,
    this.onHide,
  });

  final Poll poll;
  final Offset dragOffset;
  final double width;
  final double height;
  final bool isDark;
  
  /// Sadece kendi swayinde aktif
  final VoidCallback? onDelete;
  
  /// Sadece baskasinin swayinde aktif
  final VoidCallback? onBlock;

  /// Sadece baskasinin swayinde aktif
  final VoidCallback? onHide;

  /// Avatar/kullanici adina dokununca yazarin profiline gidilebilir mi?
  /// Anonim swaylerde (yazar zaten gizli) ve test/seed amacli sistem
  /// anketlerinde ("Sway" test hesabi) bu davranis devre disi birakilir.
  bool get _canOpenAuthorProfile =>
      !poll.isAnonymous &&
      poll.authorUsername != null &&
      poll.authorUsername!.toLowerCase() != _systemPollAuthorUsername;

  /// Yazarin profiline gider. Eger tiklanan yazar GIRIS YAPMIS mevcut
  /// kullanicinin kendisiyse (kendi swayi), YENI BIR SAYFA ACILMAZ -
  /// bunun yerine dogrudan alt menudeki Profil sekmesine gecilir (geri
  /// tusu olan yanlis/beklenmedik bir ekran gorunmesin diye). Baska bir
  /// kullanicinin anketiyse eskisi gibi yeni sayfada acilir.
  void _openAuthorProfile(BuildContext context, WidgetRef ref) {
    final currentUserId = supabase.auth.currentUser?.id;
    if (poll.authorId == currentUserId) {
      ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProfilePage(userId: poll.authorId)),
    );
  }

  /// ITU-R BT.601 luma katsayılarına dayalı grayscale renk matrisi.
  /// [amount] 0.0 = tam renkli, 1.0 = tam gri.
  static List<double> _grayscaleMatrix(double amount) {
    final v = 1 - amount;
    const r = 0.2126, g = 0.7152, b = 0.0722;
    return [
      v + (1 - v) * r, (1 - v) * g,       (1 - v) * b,       0, 0,
      (1 - v) * r,     v + (1 - v) * g,   (1 - v) * b,       0, 0,
      (1 - v) * r,     (1 - v) * g,       v + (1 - v) * b,   0, 0,
      0,               0,                 0,                  1, 0,
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Zaten oylanmis veya sonuclanmis kartlarda surukleme bir oy yonu
    // anlamina gelmedigi icin renkli yon ipucu (tint) gosterilmez.
    final tintOpacity =
        (poll.isVoted || poll.isConcluded) ? 0.0 : (dragOffset.dx.abs() / 260).clamp(0.0, 0.25);
    final tintColor = dragOffset.dx > 0 ? AppTheme.actionSky : AppTheme.actionCoral;

    // --- Skip (yukarı kaydırma) görsel efekti ---
    // Sadece dikey baskın harekette (dy negatif, dy > dx * 1.4) aktif olur.
    const double kSkipThreshold = 100.0;
    final isVerticalDominant = dragOffset.dy < -20 &&
        dragOffset.dy.abs() > dragOffset.dx.abs() * 1.4;
    final skipT = isVerticalDominant
        ? (dragOffset.dy.abs() / kSkipThreshold).clamp(0.0, 1.0)
        : 0.0;

    // Opacity: 1.0 → 0.55 (asla tam kaybolmaz; kart okunabilir kalır)
    final skipOpacity = lerpDouble(1.0, 0.55, skipT)!;
    // Grayscale: 0.0 → 0.85 (tam gri değil; renk izi kalır)
    final skipGrayscale = lerpDouble(0.0, 0.85, skipT)!;
    // Gri sis: 0.0 → 0.18
    final skipOverlayAlpha = lerpDouble(0.0, 0.18, skipT)!;

    final cardChild = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: AppTheme.softShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, ref, isDark),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  poll.question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: poll.pollType == 'ab' ? _buildAbImages(isDark) : _buildSingleImage(isDark),
              ),
            ],
          ),
          // Yatay oy yönü tinti (kırmızı/mavi) — mevcut
          IgnorePointer(
            child: Container(color: tintColor.withValues(alpha: tintOpacity)),
          ),
          // Dikey skip gri sisi
          if (skipOverlayAlpha > 0)
            IgnorePointer(
              child: Container(
                color: Colors.grey.withValues(alpha: skipOverlayAlpha),
              ),
            ),
          // "GEÇ ↑" rozeti
          if (skipT > 0.08)
            Positioned(
              top: 20,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Opacity(
                    opacity: skipT.clamp(0.0, 1.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.keyboard_arrow_up_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'GEÇ',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    // Grayscale efekti ColorFiltered ile uygulanır; skipT == 0 ise
    // gereksiz yere wrap etmeyiz (performans).
    if (skipT == 0.0) return cardChild;

    return Opacity(
      opacity: skipOpacity,
      child: ColorFiltered(
        colorFilter: ColorFilter.matrix(_grayscaleMatrix(skipGrayscale)),
        child: cardChild,
      ),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref, bool isDark) {
    final canOpenProfile = _canOpenAuthorProfile;
    final isOwnSway = poll.authorId == supabase.auth.currentUser?.id;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: canOpenProfile ? () => _openAuthorProfile(context, ref) : null,
            // Profile gidilebilen (anonim olmayan, gercek kullanici) swaylerde
            // GERCEK profil fotografi gosterilir (UserAvatar, uygulamanin her
            // yerinde kullanilan ayni bilesen). Anonim/sistem anketlerinde
            // kimlik gizliligini bozmamak icin eski jenerik ikon kalir.
            child: canOpenProfile
                ? UserAvatar(userId: poll.authorId, radius: 16)
                : CircleAvatar(
                    radius: 16,
                    backgroundColor: AppTheme.primaryBrand.withValues(alpha: 0.12),
                    child: Icon(Icons.person, size: 17, color: AppTheme.primaryBrand),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: canOpenProfile ? () => _openAuthorProfile(context, ref) : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      poll.displayAuthorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14, color: isDark ? Colors.white : const Color(0xFF1C1C1E)),
                    ),
                  ),
                  if (isOwnSway) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryBrand.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppTheme.primaryBrand.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'Senin',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryBrand,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (poll.isVoted) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [
                    AppTheme.primaryBrand.withValues(alpha: 0.9),
                    const Color(0xFF8B5CF6).withValues(alpha: 0.9),
                  ],
                ),
              ),
              child: Text(
                '✓ Swayledin',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            formatRelativeTime(poll.createdAt),
            style: GoogleFonts.inter(fontSize: 12, color: isDark ? const Color(0xFF98989A) : const Color(0xFF8E8E93), fontWeight: FontWeight.w400),
          ),
          if ((isOwnSway && onDelete != null) || (!isOwnSway && (onBlock != null || onHide != null))) ...[
            const SizedBox(width: 2),
            SizedBox(
              width: 32,
              height: 32,
              child: Theme(
                data: Theme.of(context).copyWith(
                  popupMenuTheme: PopupMenuThemeData(
                    color: isDark ? AppTheme.darkCardElevated : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                        width: 1,
                      ),
                    ),
                    elevation: 12,
                    shadowColor: Colors.black.withValues(alpha: 0.25),
                  ),
                ),
                child: PopupMenuButton<String>(
                  offset: const Offset(0, 40),
                  constraints: const BoxConstraints(minWidth: 190),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert,
                    size: 18,
                    color: isDark ? const Color(0xFF98989A) : const Color(0xFF8E8E93),
                  ),
                  tooltip: 'Sway seçenekleri',
                  onSelected: (value) {
                    if (value == 'delete') {
                      onDelete?.call();
                    } else if (value == 'block') {
                      onBlock?.call();
                    } else if (value == 'hide') {
                      onHide?.call();
                    }
                  },
                  itemBuilder: (context) => [
                    if (isOwnSway)
                      PopupMenuItem<String>(
                        value: 'delete',
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: AppTheme.actionCoral.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.delete_outline, color: AppTheme.actionCoral, size: 17),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Bu sway\'i sil',
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.actionCoral,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      if (!poll.isAnonymous)
                        PopupMenuItem<String>(
                          value: 'block',
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: AppTheme.actionCoral.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.block, color: AppTheme.actionCoral, size: 17),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Engelle',
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.actionCoral,
                                ),
                              ),
                            ],
                          ),
                        ),
                      PopupMenuItem<String>(
                        value: 'hide',
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.visibility_off_outlined, color: isDark ? Colors.white70 : Colors.black54, size: 17),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Bu sway\'i gösterme',
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white70 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Popup menuye gecildigi icin _showOptionsSheet kaldirildi.

  Widget _buildAbImages(bool isDark) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _networkImage(isDark, poll.optionA?.imageUrl),
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: _optionBadge('A', AppTheme.actionCoral, poll.optionA?.label),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _networkImage(isDark, poll.optionB?.imageUrl),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: _optionBadge('B', AppTheme.actionSky, poll.optionB?.label),
                  ),
                ],
              ),
            ),
          ],
        ),
        // VS butonunun arkasindan boydan boya gecen ince cam efektli cizgi.
        Align(
          alignment: Alignment.center,
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Container(
                height: 1.5,
                width: double.infinity,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
          ),
        ),
        const VsBadge(size: 40),
      ],
    );
  }

  Widget _buildSingleImage(bool isDark) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _networkImage(isDark, poll.optionYes?.imageUrl),
        Positioned(left: 10, bottom: 10, child: _optionBadge('H', AppTheme.actionCoral, 'Hayır')),
        Positioned(
          right: 10,
          bottom: 10,
          child: _optionBadge('E', AppTheme.actionSky, 'Evet'),
        ),
      ],
    );
  }

  /// Gorselin alt kosesinde, yatay bir kapsul (hap) icinde onde renkli harf
  /// dairesi, hemen yaninda secenegin metni ("Secenek A" gibi). Kapsulun
  /// zemini yari saydam/buzlu-cam gorunumlu, koseleri tam yuvarlak (30).
  Widget _optionBadge(String key, Color color, String? label) {
    final displayLabel = (label != null && label.isNotEmpty) ? label : 'Seçenek $key';

    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1),
            boxShadow: AppTheme.softShadowSmall,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color, color.withValues(alpha: 0.75)],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  key,
                  style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                displayLabel,
                style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _networkImage(bool isDark, String? url) {
    return BlurredFitImage(
      url: url,
      placeholder: Container(
        color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF0F0F0),
      ),
    );
  }
}

/// Oy vermeden ONCEKI (pre-vote) durumda, A/B/kalp buton grubunun altinda
/// gosterilen "Toplam X Oy" yazisi - PollResultBars'taki (oylandiktan
/// sonraki) AYNI stil (gri renk, kucuk/okunakli boyut) ile tutarli.
class _PreVoteTotalText extends ConsumerWidget {
  const _PreVoteTotalText({required this.pollId});

  final String pollId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(pollResultsProvider(pollId));

    return resultsAsync.when(
      data: (results) {
        final totalVotes = results.values.fold<int>(
          0,
          (sum, r) => sum + ((r['vote_count'] as num?) ?? 0).toInt(),
        );
        return Text(
          'Toplam ${_formatVoteCount(totalVotes)} Oy',
          style: GoogleFonts.inter(fontSize: 11.5, color: AppTheme.secondaryText(context), fontWeight: FontWeight.w500),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

/// Zaten oylanmis bir sway kartinin altinda, standart A/B oylama
/// butonlarinin YERINE gosterilen premium sonuc gorunumu: iki yan yana
/// animasyonlu ilerleme cubugu (A = mercan, B = mor gradyan), aralarinda
/// TAM MERKEZDE kalp (favori) butonu ve onun hemen altinda ortalanmis
/// toplam oy sayisi - simetrik/dengeli bir kompozisyon icin. Sonuclar
/// get_poll_results RPC'sinden (pollResultsProvider) canli olarak cekilir.
class _FavoriteHeartButton extends StatelessWidget {
  const _FavoriteHeartButton({
    required this.isFavorited,
    required this.onTap,
    required this.size,
  });

  final bool isFavorited;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark 
            ? AppTheme.darkCardElevated 
            : Colors.black.withValues(alpha: 0.05),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Icon(
            isFavorited ? Icons.favorite : Icons.favorite_border,
            color: isFavorited ? AppTheme.actionCoral : AppTheme.secondaryText(context),
            size: size * 0.55,
          ),
        ),
      ),
    );
  }
}

class PollResultBars extends ConsumerWidget {
  const PollResultBars({
    super.key,
    required this.poll,
    this.isFavorited = false,
    this.onToggleFavorite,
  });

  final Poll poll;
  final bool isFavorited;
  final VoidCallback? onToggleFavorite;

  static const _heartSize = 46.0;
  // Cubuklarin arasindaki bosluk, ortadaki kalp butonunu rahatca
  // sigdiracak kadar genis tutuluyor ki buton hicbir cubugun uzerine
  // binmesin.
  static const _heartGap = _heartSize + 16;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(pollResultsProvider(poll.id));
    final isAb = poll.pollType == 'ab';
    final optionLeft = isAb ? poll.optionA : poll.optionYes;
    final optionRight = isAb ? poll.optionB : poll.optionNo;

    return resultsAsync.when(
      data: (results) {
        final leftResult = optionLeft != null ? results[optionLeft.id] : null;
        final rightResult = optionRight != null ? results[optionRight.id] : null;
        final leftPercent = (leftResult?['vote_percentage'] as num?)?.toDouble() ?? 0;
        final rightPercent = (rightResult?['vote_percentage'] as num?)?.toDouble() ?? 0;
        final totalVotes = ((leftResult?['vote_count'] as num?) ?? 0).toInt() +
            ((rightResult?['vote_count'] as num?) ?? 0).toInt();

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _AnimatedResultBar(
                        percent: leftPercent,
                        color: AppTheme.actionCoral,
                        isChosen: poll.votedOptionId != null && poll.votedOptionId == optionLeft?.id,
                      ),
                    ),
                    const SizedBox(width: _heartGap),
                    Expanded(
                      child: _AnimatedResultBar(
                        percent: rightPercent,
                        color: const Color(0xFF8B5CF6),
                        isChosen: poll.votedOptionId != null && poll.votedOptionId == optionRight?.id,
                      ),
                    ),
                  ],
                ),
                // Kalp (favori) butonu artik sag kenarda degil, iki cubugun
                // TAM ORTASINDA duruyor.
                _FavoriteHeartButton(
                  isFavorited: isFavorited,
                  size: _heartSize,
                  onTap: onToggleFavorite,
                ),
              ],
            ),
            const SizedBox(height: 8),
            // "Toplam X Oy" yazisi, ortadaki kalp butonuna gore ortalanmis
            // sekilde tam merkezde - artik kenara kaymiyor.
            Text(
              'Toplam ${_formatVoteCount(totalVotes)} Oy',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 11.5, color: AppTheme.secondaryText(context), fontWeight: FontWeight.w500),
            ),
          ],
        );
      },
      loading: () => const SizedBox(
        height: 46,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

/// Tek bir sonuc cubugu: buzlu cam (frosted glass) zemin uzerinde, ekran
/// acildiginda yumusak bir egriyle (Curves.easeOutCubic) 0'dan gercek
/// yuzdeye dolan gradyanli bir dolgu. Kullanicinin secimi bu cubuktaysa
/// (isChosen) ince renkli bir cerceve ile vurgulanir.
class _AnimatedResultBar extends StatelessWidget {
  const _AnimatedResultBar({
    required this.percent,
    required this.color,
    required this.isChosen,
  });

  final double percent; // 0-100
  final Color color;
  final bool isChosen;

  @override
  Widget build(BuildContext context) {
    final clampedPercent = percent.clamp(0.0, 100.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: 46,
      // Secili/oylanmis cubugu artik kalin bir cerceve ile degil, hafif bir
      // golge farkiyla vurguluyoruz - bos/dolmamis kisimda ASLA kenarlik
      // (Border) yok, cam gibi puruzsuz bir gorunum icin.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: isChosen
            ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 4))]
            : AppTheme.softShadowSmall,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          // KRITIK DUZELTME: Stack'in kendi hizalamasi Alignment.center
          // oldugunda, asagidaki FractionallySizedBox kucuk bir widthFactor
          // ile kendi genisligini kisalttiginda Stack onu ORTAYA hizaliyor -
          // bu da dolgunun soldan degil ortadan baslayip acilmis gibi
          // gorunmesine sebep oluyordu. Alignment.centerLeft ile dolgu
          // her zaman sol kenardan baslayip saga dogru akiyor.
          alignment: Alignment.centerLeft,
          children: [
            // Cam gibi puruzsuz, ASLA kut beyaz/siyah olmayan yari-saydam
            // gri zemin - acik modda cok hafif, koyu modda biraz daha
            // yogun transparan gri.
            Container(color: Colors.grey.withValues(alpha: isDark ? 0.2 : 0.1)),
            // Oy oranina gore, uygulamanin ana gradyan renkleriyle dolan kisim.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: clampedPercent / 100),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: value,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [color.withValues(alpha: 0.85), color],
                      ),
                    ),
                  ),
                );
              },
            ),
            // Yuzde metni: dolgu >= %50 iken beyaz (renkli zemin uzerinde),
            // aksi halde koyu (cam zemin uzerinde) - her durumda okunakli.
            // Stack'in hizalamasi artik centerLeft oldugu icin metin burada
            // ACIKCA ortalanir - aksi halde sola yapisirdi.
            Align(
              alignment: Alignment.center,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: clampedPercent),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => Text(
                  '%${value.round()}',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: value >= 50 ? Colors.white : AppTheme.primaryText(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "1.240" gibi Turkce nokta-ayracli bin gruplarina bolunmus sayi metni uretir.
String _formatVoteCount(int count) {
  final digits = count.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

class _AutoRefreshEmptyState extends StatefulWidget {
  final VoidCallback onRefresh;
  final String message;

  const _AutoRefreshEmptyState({
    required this.onRefresh,
    required this.message,
  });

  @override
  State<_AutoRefreshEmptyState> createState() => _AutoRefreshEmptyStateState();
}

class _AutoRefreshEmptyStateState extends State<_AutoRefreshEmptyState> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Arka planda 5 saniyede bir otomatik yenile
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      widget.onRefresh();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppTheme.secondaryText(context),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
