import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/polls/favorite_repository.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/polls/swipe_feed_provider.dart';
import '../../core/polls/vote_repository.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/poll.dart';

/// Sway (Tinder tarzi swipe) ekrani.
///
/// Iki modda calisir:
/// - Genel mod (categoryId == null): alt gezinme cubugundaki "Sway" sekmesi
///   buradan acilir, get_swipe_feed() ile "senin icin" siralanmis genel akis.
/// - Kategori modu (categoryId != null): Kesfet gridinden bir ankete
///   dokunulunca acilir, SADECE o kategoriden anketleri (tiklanan anket ilk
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
  // tutuluyor (kart tiklanan ankete gore siralanmasi gerektigi icin) - bu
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

  void _refresh() {
    if (widget.followingOnly) {
      ref.invalidate(followingFeedProvider);
    } else if (widget.categoryId == null) {
      ref.invalidate(swipeFeedProvider);
    } else {
      setState(() {
        _categoryFuture = fetchCategoryScopedSwipeFeed(
          categoryId: widget.categoryId!,
          initialPollId: widget.initialPollId,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoryId = widget.categoryId;
    final followingOnly = widget.followingOnly;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leadingWidth: 96,
        leading: const Padding(
          padding: EdgeInsets.only(left: 8),
          child: CoinBalanceChip(),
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
            child: CircleAvatar(
              radius: 16,
              backgroundColor: scheme.primary.withOpacity(0.15),
              child: Icon(Icons.person, size: 18, color: scheme.primary),
            ),
          ),
        ],
      ),
      body: followingOnly
          ? ref.watch(followingFeedProvider).when(
                data: (polls) => _SwipeBody(
                  polls: polls,
                  emptyMessage:
                      'Henüz kimseyi takip etmiyorsun.\nBirini takip ettiğinde sway\'leri burada görünecek.',
                  onRefresh: _refresh,
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Anketler yüklenemedi: $e')),
              )
          : categoryId == null
              ? ref.watch(swipeFeedProvider).when(
                    data: (polls) => _SwipeBody(polls: polls, onRefresh: _refresh),
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Anketler yüklenemedi: $e')),
                  )
              : FutureBuilder<List<Poll>>(
                  future: _categoryFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('Anketler yüklenemedi: ${snapshot.error}'));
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
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (polls.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                emptyMessage ??
                    'Şu an gösterilecek yeni anket yok.\nBirkaç anket daha oluşturmayı dene!',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Yenile'),
              ),
            ],
          ),
        ),
      );
    }
    return _SwipeDeck(
      initialPolls: polls,
      onRefresh: onRefresh,
      onVote: (poll, optionId) async {
        await ref.read(voteRepositoryProvider).castVote(pollId: poll.id, optionId: optionId);
        // Profildeki "Swaylediklerim" sekmesi bu oy ile guncellensin (o anket
        // henuz sonuclanmamis olsa da bir sonraki ziyarette taze veri gelsin).
        final userId = supabase.auth.currentUser?.id;
        if (userId != null) ref.invalidate(voteHistoryProvider(userId));
      },
      onUndo: (pollId) => ref.read(voteRepositoryProvider).undoVote(pollId: pollId),
      onToggleFavorite: (pollId, isFavorited) async {
        if (isFavorited) {
          await ref.read(favoriteRepositoryProvider).addFavorite(pollId);
        } else {
          await ref.read(favoriteRepositoryProvider).removeFavorite(pollId);
        }
        // Profil sayfasi IndexedStack icinde onceden yuklendigi icin
        // favoritedPollsProvider'in cache'i bayat kalabiliyor; burada
        // invalidate ederek Profil'e gidildiginde taze liste cekilmesini
        // (ya da halihazirda acik ise anlik yenilenmesini) sagliyoruz.
        final userId = supabase.auth.currentUser?.id;
        if (userId != null) ref.invalidate(favoritedPollsProvider(userId));
      },
    );
  }
}

class _SwipeDeck extends StatefulWidget {
  const _SwipeDeck({
    required this.initialPolls,
    required this.onVote,
    required this.onUndo,
    required this.onToggleFavorite,
    required this.onRefresh,
  });

  final List<Poll> initialPolls;
  final Future<void> Function(Poll poll, String optionId) onVote;
  final Future<void> Function(String pollId) onUndo;
  final Future<void> Function(String pollId, bool isFavorited) onToggleFavorite;
  final VoidCallback onRefresh;

  @override
  State<_SwipeDeck> createState() => _SwipeDeckState();
}

/// Geri Al yiginindaki tek bir kayit: hangi anket ne yone (A/B ya da
/// Evet/Hayır) oylanmıştı.
class _VoteHistoryEntry {
  const _VoteHistoryEntry({required this.poll, required this.wasRight});

  final Poll poll;
  final bool wasRight;
}

class _SwipeDeckState extends State<_SwipeDeck> with SingleTickerProviderStateMixin {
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
        _completeSwipe();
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
  final Set<String> _favoritedPollIds = {};

  /// Bu oturumda oylanan tum kartlarin gecmisi (yigin/stack). Geri Al
  /// butonuna basildiginda en sondan geriye, istenildigi kadar (tum destenin
  /// basina kadar) geri donulebilmesi icin tek bir kayit yerine liste tutulur.
  final List<_VoteHistoryEntry> _voteHistory = [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() => _dragOffset += details.delta);
  }

  void _onPanEnd(DragEndDetails details) {
    const threshold = 120.0;
    if (_dragOffset.dx.abs() > threshold) {
      _flingAway(toRight: _dragOffset.dx > 0);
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
    if (_index >= _polls.length || _isAnimatingPosition) return;
    final screenWidth = MediaQuery.of(context).size.width;
    final end = Offset(toRight ? screenWidth * 1.5 : -screenWidth * 1.5, _dragOffset.dy);
    _isFlingingAway = true;
    _isAnimatingPosition = true;
    _pendingIsRight = toRight;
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

  Future<void> _handleUndo() async {
    // Kart hala hareket ederken (kaydiriliyor/geri geliyor) yeni bir geri al
    // isteminin animasyonu bozmasini onlemek icin bekletiyoruz.
    if (_isAnimatingPosition || _voteHistory.isEmpty || _index == 0) return;
    final entry = _voteHistory.removeLast();

    try {
      await widget.onUndo(entry.poll.id);

      final screenWidth = MediaQuery.of(context).size.width;
      final startOffset = Offset(entry.wasRight ? screenWidth * 1.5 : -screenWidth * 1.5, 0);

      setState(() {
        _index--;
        _polls[_index] = entry.poll;
        _dragOffset = startOffset;
      });

      // Kart, kaydirildigi yonden geri kayarak merkeze donsun.
      _isFlingingAway = false;
      _isAnimatingPosition = true;
      _flyAnimation = Tween<Offset>(begin: startOffset, end: Offset.zero)
          .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
      _controller.forward(from: 0);
    } catch (e) {
      // Basarisiz olursa gecmise geri koyup kullanicinin tekrar deneyebilmesini sagla.
      _voteHistory.add(entry);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Geri alınamadı: $e')));
      }
    }
  }

  Future<void> _toggleFavorite(String pollId) async {
    final isNowFavorited = !_favoritedPollIds.contains(pollId);
    setState(() {
      if (isNowFavorited) {
        _favoritedPollIds.add(pollId);
      } else {
        _favoritedPollIds.remove(pollId);
      }
    });

    try {
      await widget.onToggleFavorite(pollId, isNowFavorited);
    } catch (e) {
      if (mounted) {
        setState(() {
          if (isNowFavorited) {
            _favoritedPollIds.remove(pollId);
          } else {
            _favoritedPollIds.add(pollId);
          }
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Favori güncellenemedi: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_index >= _polls.length) {
      return Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Bu turda gösterilecek başka anket kalmadı.\nDaha sonra tekrar dene!',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: widget.onRefresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Yenile'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Son oylanan kart(lar) da geri alinabilsin diye buton burada da durur.
          if (_voteHistory.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: _OutlinedActionButton(
                icon: Icons.replay,
                color: AppTheme.actionUndo,
                size: 48,
                onTap: _handleUndo,
              ),
            ),
        ],
      );
    }

    final poll = _polls[_index];
    final nextPoll = _index + 1 < _polls.length ? _polls[_index + 1] : null;

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Karti mevcut alani mumkun oldugunca doldur (eskiden sabit
              // 340x540'ti, kucuk gorunuyordu) ama tasmadan - kenarlarda kucuk
              // bir bosluk birakip yatay/dikey sinirlarin ikisine de uyuyoruz.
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
                            ),
                          ),
                        GestureDetector(
                          onPanUpdate: _onPanUpdate,
                          onPanEnd: _onPanEnd,
                          child: Transform.translate(
                            offset: currentOffset,
                            child: Transform.rotate(
                              angle: angle,
                              child: _PollCard(
                                poll: poll,
                                dragOffset: currentOffset,
                                width: cardWidth,
                                height: cardHeight,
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
        _buildActionBar(poll),
      ],
    );
  }

  /// Alt buton cubugu: Geri Al (beyaz/gri) / A (mercan cerceveli) /
  /// B (mavi cerceveli) / Favori (dolu nane yesili kalp). Tekli (Evet/Hayir)
  /// anketlerde A/B yerine X/Check ikonlari kullanilir.
  Widget _buildActionBar(Poll poll) {
    final isFavorited = _favoritedPollIds.contains(poll.id);
    final isAb = poll.pollType == 'ab';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _OutlinedActionButton(
            icon: Icons.replay,
            color: AppTheme.actionUndo,
            size: 48,
            onTap: _voteHistory.isNotEmpty ? _handleUndo : null,
          ),
          isAb
              ? _LetterButton(letter: 'A', color: AppTheme.actionCoral, onTap: () => _flingAway(toRight: false))
              : _OutlinedActionButton(
                  icon: Icons.close,
                  color: AppTheme.actionCoral,
                  size: 60,
                  onTap: () => _flingAway(toRight: false),
                ),
          isAb
              ? _LetterButton(letter: 'B', color: AppTheme.actionSky, onTap: () => _flingAway(toRight: true))
              : _OutlinedActionButton(
                  icon: Icons.check,
                  color: AppTheme.actionSky,
                  size: 60,
                  onTap: () => _flingAway(toRight: true),
                ),
          _ActionButton(
            icon: isFavorited ? Icons.favorite : Icons.favorite_border,
            backgroundColor: AppTheme.mint,
            iconColor: Colors.white,
            size: 54,
            onTap: () => _toggleFavorite(poll.id),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.size,
    required this.onTap,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;
    return Material(
      color: isEnabled ? backgroundColor : Colors.grey.shade200,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: backgroundColor.withOpacity(0.4),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: isEnabled ? iconColor : Colors.grey.shade400, size: size * 0.46),
        ),
      ),
    );
  }
}

/// Beyaz zemin + renkli cerceve/ikon: prototipteki A/B/geri-al butonlarinin
/// "outlined" gorunumu.
class _OutlinedActionButton extends StatelessWidget {
  const _OutlinedActionButton({
    required this.icon,
    required this.color,
    required this.size,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;
    final effectiveColor = isEnabled ? color : Colors.grey.shade300;
    return Material(
      color: Colors.white,
      shape: CircleBorder(side: BorderSide(color: effectiveColor, width: 2)),
      elevation: 3,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: effectiveColor, size: size * 0.46),
        ),
      ),
    );
  }
}

/// A / B icin: beyaz zemin, renkli kalin cerceve, icinde renkli kalin harf -
/// prototipteki "outlined" A/B butonlarina uygun.
class _LetterButton extends StatelessWidget {
  const _LetterButton({required this.letter, required this.color, required this.onTap});

  final String letter;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: CircleBorder(side: BorderSide(color: color, width: 2.4)),
      elevation: 3,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 60,
          height: 60,
          child: Center(
            child: Text(
              letter,
              style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 22),
            ),
          ),
        ),
      ),
    );
  }
}

/// Anket kartı: beyaz zemin, ust kisimda yazar+zaman, altinda soru, altinda
/// A/B icin alt alta gorseller (aralarinda VS rozeti) ya da tekli anket icin
/// tam gorsel. Prototipteki "Twitter tarzi post karti" gorunumune uygun.
class _PollCard extends StatelessWidget {
  const _PollCard({
    required this.poll,
    required this.dragOffset,
    required this.width,
    required this.height,
  });

  final Poll poll;
  final Offset dragOffset;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tintOpacity = (dragOffset.dx.abs() / 260).clamp(0.0, 0.25);
    final tintColor = dragOffset.dx > 0 ? AppTheme.actionSky : AppTheme.actionCoral;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 18, offset: Offset(0, 10))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  poll.question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppTheme.slate900,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: poll.pollType == 'ab' ? _buildAbImages() : _buildSingleImage(),
              ),
            ],
          ),
          IgnorePointer(
            child: Container(color: tintColor.withOpacity(tintOpacity)),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppTheme.coral.withOpacity(0.12),
            child: Icon(Icons.person, size: 17, color: AppTheme.coral),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              poll.displayAuthorName,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppTheme.slate900),
            ),
          ),
          Text(
            formatRelativeTime(poll.createdAt),
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildAbImages() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _networkImage(poll.optionA?.imageUrl),
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: _optionBadge('A', AppTheme.actionCoral, poll.optionA?.label),
                  ),
                ],
              ),
            ),
            Container(height: 2, color: Colors.white),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _networkImage(poll.optionB?.imageUrl),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: _optionBadge('B', AppTheme.actionSky, poll.optionB?.label, mirrored: true),
                  ),
                ],
              ),
            ),
          ],
        ),
        const VsBadge(size: 40),
      ],
    );
  }

  Widget _buildSingleImage() {
    return Stack(
      fit: StackFit.expand,
      children: [
        _networkImage(poll.optionYes?.imageUrl),
        Positioned(left: 10, bottom: 10, child: _optionBadge('H', AppTheme.actionCoral, 'Hayır')),
        Positioned(
          right: 10,
          bottom: 10,
          child: _optionBadge('E', AppTheme.actionSky, 'Evet', mirrored: true),
        ),
      ],
    );
  }

  /// Prototipteki gibi: gorselin uzerinde dolu renkli harf dairesi + yaninda
  /// beyaz, golgeli kalin metin (arka plan pili yok, direkt gorsel uzerinde).
  Widget _optionBadge(String key, Color color, String? label, {bool mirrored = false}) {
    const shadow = [Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 1))];
    final circle = Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.white, width: 1.6),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
      ),
      alignment: Alignment.center,
      child: Text(key, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
    );
    final hasLabel = label != null && label.isNotEmpty;
    final text = hasLabel
        ? Text(
            label,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14, shadows: shadow),
          )
        : null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: mirrored
          ? [if (text != null) ...[text, const SizedBox(width: 8)], circle]
          : [circle, if (text != null) ...[const SizedBox(width: 8), text]],
    );
  }

  Widget _networkImage(String? url) {
    if (url == null) return Container(color: Colors.grey.shade300);
    return Image.network(url, fit: BoxFit.cover, width: double.infinity);
  }
}
