import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/polls/favorite_repository.dart';
import '../../core/polls/swipe_feed_provider.dart';
import '../../core/polls/vote_repository.dart';
import '../../models/poll.dart';

class SwipeFeedPage extends ConsumerWidget {
  const SwipeFeedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(swipeFeedProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Keşfet')),
      body: SafeArea(
        child: feedAsync.when(
          data: (polls) {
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
              onVote: (poll, optionId) => ref
                  .read(voteRepositoryProvider)
                  .castVote(pollId: poll.id, optionId: optionId),
              onToggleFavorite: (pollId, isFavorited) => isFavorited
                  ? ref.read(favoriteRepositoryProvider).addFavorite(pollId)
                  : ref.read(favoriteRepositoryProvider).removeFavorite(pollId),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Anketler yüklenemedi: $e')),
        ),
      ),
    );
  }
}

class _SwipeDeck extends StatefulWidget {
  const _SwipeDeck({
    required this.initialPolls,
    required this.onVote,
    required this.onToggleFavorite,
  });

  final List<Poll> initialPolls;
  final Future<void> Function(Poll poll, String optionId) onVote;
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
    ..addListener(() {
      if (_flyAnimation != null) setState(() => _dragOffset = _flyAnimation!.value);
    })
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && _isFlingingAway) {
        _completeSwipe();
      }
    });

  Animation<Offset>? _flyAnimation;
  bool _isFlingingAway = false;
  bool _pendingIsRight = false;
  final Set<String> _favoritedPollIds = {};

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
      // Basarisiz olursa gorsel durumu geri al.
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
    _flyAnimation = Tween<Offset>(begin: _dragOffset, end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward(from: 0);
  }

  void _flingAway({required bool toRight}) {
    final screenWidth = MediaQuery.of(context).size.width;
    final end = Offset(toRight ? screenWidth * 1.5 : -screenWidth * 1.5, _dragOffset.dy);
    _isFlingingAway = true;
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
    final angle = _dragOffset.dx / 300;

    return Center(
      child: Stack(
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
              offset: _dragOffset,
              child: Transform.rotate(
                angle: angle,
                child: _PollCard(
                  poll: poll,
                  dragOffset: _dragOffset,
                  isFavorited: _favoritedPollIds.contains(poll.id),
                  onFavoriteTap: () => _toggleFavorite(poll.id),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Anket kartı: 'ab' tipinde iki görsel yan yana, 'single' tipinde tek görsel.
/// Kaydırma miktarına göre sol/sağ yönlendirme etiketleri belirir.
class _PollCard extends StatelessWidget {
  const _PollCard({
    required this.poll,
    required this.dragOffset,
    this.isFavorited = false,
    this.onFavoriteTap,
  });

  final Poll poll;
  final Offset dragOffset;
  final bool isFavorited;
  final VoidCallback? onFavoriteTap;

  @override
  Widget build(BuildContext context) {
    final leftOpacity = (-dragOffset.dx / 150).clamp(0.0, 1.0);
    final rightOpacity = (dragOffset.dx / 150).clamp(0.0, 1.0);

    final leftLabel = poll.pollType == 'ab' ? (poll.optionA?.label ?? 'A') : 'HAYIR';
    final rightLabel = poll.pollType == 'ab' ? (poll.optionB?.label ?? 'B') : 'EVET';

    return Container(
      width: 340,
      height: 520,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          poll.pollType == 'ab' ? _buildAbImages() : _buildSingleImage(),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                ),
              ),
              child: Text(
                poll.question,
                style: const TextStyle(
                    color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Positioned(
            top: 40,
            left: 20,
            child: Opacity(opacity: leftOpacity, child: _directionBadge(leftLabel, Colors.red)),
          ),
          Positioned(
            top: 40,
            right: 20,
            child: Opacity(opacity: rightOpacity, child: _directionBadge(rightLabel, Colors.green)),
          ),
          if (onFavoriteTap != null)
            Positioned(
              top: 12,
              right: 12,
              child: Material(
                color: Colors.black45,
                shape: const CircleBorder(),
                child: IconButton(
                  icon: Icon(
                    isFavorited ? Icons.favorite : Icons.favorite_border,
                    color: isFavorited ? Colors.redAccent : Colors.white,
                  ),
                  onPressed: onFavoriteTap,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _directionBadge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 3),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18),
        ),
      );

  Widget _buildAbImages() {
    return Row(
      children: [
        Expanded(child: _networkImage(poll.optionA?.imageUrl)),
        Expanded(child: _networkImage(poll.optionB?.imageUrl)),
      ],
    );
  }

  Widget _buildSingleImage() => _networkImage(poll.optionYes?.imageUrl);

  Widget _networkImage(String? url) {
    if (url == null) return Container(color: Colors.grey.shade300);
    return Image.network(url, fit: BoxFit.cover);
  }
}
