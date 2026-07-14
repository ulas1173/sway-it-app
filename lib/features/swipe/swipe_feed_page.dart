import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/polls/favorite_repository.dart';
import '../../core/polls/swipe_feed_provider.dart';
import '../../core/polls/vote_repository.dart';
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
class SwipeFeedPage extends ConsumerWidget {
  const SwipeFeedPage({super.key, this.categoryId, this.initialPollId});

  final String? categoryId;
  final String? initialPollId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        leadingWidth: 96,
        leading: const Padding(
          padding: EdgeInsets.only(left: 8),
          child: CoinBalanceChip(),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [scheme.primary, scheme.secondary]),
              ),
            ),
            const SizedBox(width: 6),
            const Text('SwayIt'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CircleAvatar(
              radius: 15,
              backgroundColor: Colors.grey.shade300,
              child: Icon(Icons.person, size: 16, color: Colors.grey.shade600),
            ),
          ),
        ],
      ),
      body: categoryId == null
          ? ref.watch(swipeFeedProvider).when(
                data: (polls) => _SwipeBody(polls: polls),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Anketler yüklenemedi: $e')),
              )
          : FutureBuilder<List<Poll>>(
              future: fetchCategoryScopedSwipeFeed(
                categoryId: categoryId!,
                initialPollId: initialPollId,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Anketler yüklenemedi: ${snapshot.error}'));
                }
                return _SwipeBody(polls: snapshot.data ?? const []);
              },
            ),
    );
  }
}

class _SwipeBody extends ConsumerWidget {
  const _SwipeBody({required this.polls});

  final List<Poll> polls;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (polls.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Şu an gösterilecek yeni anket yok.\nBirkaç anket daha oluşturmayı dene!',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return _SwipeDeck(
      initialPolls: polls,
      onVote: (poll, optionId) =>
          ref.read(voteRepositoryProvider).castVote(pollId: poll.id, optionId: optionId),
      onUndo: (pollId) => ref.read(voteRepositoryProvider).undoVote(pollId: pollId),
      onToggleFavorite: (pollId, isFavorited) => isFavorited
          ? ref.read(favoriteRepositoryProvider).addFavorite(pollId)
          : ref.read(favoriteRepositoryProvider).removeFavorite(pollId),
    );
  }
}

class _SwipeDeck extends StatefulWidget {
  const _SwipeDeck({
    required this.initialPolls,
    required this.onVote,
    required this.onUndo,
    required this.onToggleFavorite,
  });

  final List<Poll> initialPolls;
  final Future<void> Function(Poll poll, String optionId) onVote;
  final Future<void> Function(String pollId) onUndo;
  final Future<void> Function(String pollId, bool isFavorited) onToggleFavorite;

  @override
  State<_SwipeDeck> createState() => _SwipeDeckState();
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

  Poll? _lastVotedPoll;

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
    if (_index >= _polls.length) return;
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
    final option = _resolveOption(poll, _pendingIsRight);

    setState(() {
      _index++;
      _dragOffset = Offset.zero;
      _isFlingingAway = false;
      _isAnimatingPosition = false;
    });

    if (option == null) return;

    try {
      await widget.onVote(poll, option.id);
      if (mounted) setState(() => _lastVotedPoll = poll);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Oy kaydedilemedi: $e')));
      }
    }
  }

  Future<void> _handleUndo() async {
    final poll = _lastVotedPoll;
    if (poll == null || _index == 0) return;

    try {
      await widget.onUndo(poll.id);
      setState(() {
        _index--;
        _polls[_index] = poll;
        _dragOffset = Offset.zero;
        _lastVotedPoll = null;
      });
    } catch (e) {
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
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Bu turda gösterilecek başka anket kalmadı.\nDaha sonra tekrar dene!',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final poll = _polls[_index];
    final nextPoll = _index + 1 < _polls.length ? _polls[_index + 1] : null;

    return Column(
      children: [
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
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
                        child: _PollCard(poll: nextPoll, dragOffset: Offset.zero),
                      ),
                    GestureDetector(
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: Transform.translate(
                        offset: currentOffset,
                        child: Transform.rotate(
                          angle: angle,
                          child: _PollCard(poll: poll, dragOffset: currentOffset),
                        ),
                      ),
                    ),
                  ],
                );
              },
              ),
            ),
          ),
        ),
        _buildActionBar(poll),
      ],
    );
  }

  /// Alt buton cubugu: Geri Al / A(kirmizi) / Favori(kalp) / B(mavi).
  /// Tekli (Evet/Hayir) anketlerde A/B yerine X/Check ikonlari kullanilir.
  Widget _buildActionBar(Poll poll) {
    final isFavorited = _favoritedPollIds.contains(poll.id);
    final isAb = poll.pollType == 'ab';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _ActionButton(
            icon: Icons.replay,
            color: Colors.grey.shade500,
            size: 46,
            onTap: _lastVotedPoll != null ? _handleUndo : null,
          ),
          isAb
              ? _LetterButton(letter: 'A', color: Colors.red, onTap: () => _flingAway(toRight: false))
              : _ActionButton(
                  icon: Icons.close,
                  color: Colors.redAccent,
                  size: 60,
                  onTap: () => _flingAway(toRight: false),
                ),
          _ActionButton(
            icon: isFavorited ? Icons.favorite : Icons.favorite_border,
            color: Colors.pinkAccent,
            size: 46,
            onTap: () => _toggleFavorite(poll.id),
          ),
          isAb
              ? _LetterButton(letter: 'B', color: Colors.blue, onTap: () => _flingAway(toRight: true))
              : _ActionButton(
                  icon: Icons.check,
                  color: Colors.blue,
                  size: 60,
                  onTap: () => _flingAway(toRight: true),
                ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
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
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: isEnabled ? color : Colors.grey.shade300, size: size * 0.5),
        ),
      ),
    );
  }
}

/// A / B icin: beyaz zemin, renkli cerceve, kalin renkli harf - prototipteki
/// gibi.
class _LetterButton extends StatelessWidget {
  const _LetterButton({required this.letter, required this.color, required this.onTap});

  final String letter;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: CircleBorder(side: BorderSide(color: color, width: 2.5)),
      elevation: 3,
      child: InkWell(
        customBorder: CircleBorder(side: BorderSide(color: color, width: 2.5)),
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
  const _PollCard({required this.poll, required this.dragOffset});

  final Poll poll;
  final Offset dragOffset;

  @override
  Widget build(BuildContext context) {
    final tintOpacity = (dragOffset.dx.abs() / 260).clamp(0.0, 0.25);
    final tintColor = dragOffset.dx > 0 ? Colors.blue : Colors.red;

    return Container(
      width: 340,
      height: 540,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 14, offset: Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  poll.question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: poll.pollType == 'ab' ? _buildAbImages() : _buildSingleImage(),
              ),
            ],
          ),
          IgnorePointer(
            child: Container(color: tintColor.withValues(alpha: tintOpacity)),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: Colors.grey.shade200,
            child: Icon(Icons.person, size: 16, color: Colors.grey.shade500),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              poll.displayAuthorName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          Text(
            formatRelativeTime(poll.createdAt),
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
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
                    child: _optionBadge('A', Colors.red, poll.optionA?.label),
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
                    child: _optionBadge('B', Colors.blue, poll.optionB?.label),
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
        Positioned(left: 10, bottom: 10, child: _optionBadge('H', Colors.red, 'Hayır')),
        Positioned(right: 10, bottom: 10, child: _optionBadge('E', Colors.blue, 'Evet')),
      ],
    );
  }

  Widget _optionBadge(String key, Color color, String? label) {
    return Container(
      padding: const EdgeInsets.only(left: 3, right: 10, top: 3, bottom: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: color,
            child: Text(key, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
          ),
          if (label != null && label.isNotEmpty) ...[
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          ],
        ],
      ),
    );
  }

  Widget _networkImage(String? url) {
    if (url == null) return Container(color: Colors.grey.shade300);
    return Image.network(url, fit: BoxFit.cover, width: double.infinity);
  }
}
