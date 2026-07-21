import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/polls/favorite_repository.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/poll.dart';
import '../home/home_page.dart';
import '../swipe/swipe_feed_page.dart' show PollResultBars;
import 'profile_page.dart';

/// Profil sekmelerinden (Sway'lerim / Swaylediklerim / Favorilerim) bir
/// swaye dokununca acilan onizlemenin govdesi. Ana sayfadaki (Kesfet/Sway)
/// sway kartlariyla BIREBIR AYNI gorsel dili kullanir: antrasit/OLED
/// yuzeyler, yumusak golgeler, buzlu-cam secenek rozetleri ve PollResultBars
/// (swipe_feed_page.dart'taki AYNI, paylasilan bilesen) ile cizilen puruzsuz
/// yuzde cubuklari - eski "kaba gri" LinearProgressIndicator tasarimi
/// tamamen kaldirildi.
class PollPreviewCard extends ConsumerStatefulWidget {
  const PollPreviewCard({super.key, required this.poll, this.highlightOptionId});

  final Poll poll;

  /// "Swaylediklerim" sekmesinde kullanicinin secmis oldugu secenegin id'si
  /// - verilirse sonuc cubuklarinda o secenek vurgulanir (bkz.
  /// Poll.copyWithVote).
  final String? highlightOptionId;

  @override
  ConsumerState<PollPreviewCard> createState() => _PollPreviewCardState();
}

class _PollPreviewCardState extends ConsumerState<PollPreviewCard> {
  late Poll _poll;
  bool _isTogglingFavorite = false;

  @override
  void initState() {
    super.initState();
    _poll = widget.poll;
  }

  @override
  void didUpdateWidget(PollPreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Eger disaridan gelen poll degisirse (or. feed yenilendiyse), 
    // local kopyamizi tazeliyoruz ki eski veride takili kalmasin.
    if (oldWidget.poll.id != widget.poll.id) {
      _poll = widget.poll;
    } else if (oldWidget.poll.isFavorited != widget.poll.isFavorited) {
      _poll = _poll.copyWithFavorited(widget.poll.isFavorited);
    }
  }

  Future<void> _toggleFavorite() async {
    if (_isTogglingFavorite) return;
    _isTogglingFavorite = true;

    try {
      // 1. GUNCEL DURUMU OKU: Merkezi provider'dan taze degeri al, 
      // henuz yuklenmediyse poll ustundeki degeri kullan.
      final favoritedIds = ref.read(favoritedPollIdsProvider).valueOrNull;
      final isFavorited = favoritedIds != null ? favoritedIds.contains(_poll.id) : _poll.isFavorited;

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
      setState(() => _poll = _poll.copyWithFavorited(optimisticValue));

      try {
        // Artik dogrudan repository yerine merkezi Notifier'i cagiriyoruz
        await ref.read(favoritedPollIdsProvider.notifier).toggleFavorite(
          _poll.id,
          optimisticValue: optimisticValue,
        );
        
        final userId = supabase.auth.currentUser?.id;
        if (userId != null) {
          ref.invalidate(favoritedPollsProvider(userId));
        }

      } catch (e) {
        if (mounted) {
          setState(() => _poll = _poll.copyWithFavorited(!optimisticValue));
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Favori güncellenemedi: $e')));
        }
      }
    } finally {
      if (mounted) {
        _isTogglingFavorite = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Merkezi state'den gercek favori durumunu oku
    final favoritedIds = ref.watch(favoritedPollIdsProvider).valueOrNull;
    final isFavorited = favoritedIds != null ? favoritedIds.contains(_poll.id) : _poll.isFavorited;
    
    // Gorseli cizerken gercek favori durumuyla kopyalanmis poll'u kullan
    final poll = _poll.copyWithFavorited(isFavorited);
    final isAb = poll.pollType == 'ab';
    // PollResultBars, "senin secimin" vurgusunu poll.votedOptionId'den okur.
    // Profil listelerinden gelen Poll nesnelerinde bu alan normalde bos
    // olur (bkz. profile_repository.dart) - highlightOptionId verildiyse
    // gecici bir kopya ile bu bilgiyi feed'deki AYNI bilesene tasiyoruz.
    final effectivePoll = widget.highlightOptionId != null
        ? poll.copyWithVote(isVoted: true, votedOptionId: widget.highlightOptionId)
        : poll;
    final showSwayledin = effectivePoll.isVoted;

    return Container(
      // Dialog/sheet ana kapsayicisi: ekran yuksekliginin %65'i.
      height: MediaQuery.of(context).size.height * 0.65,
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard(context),
        borderRadius: BorderRadius.circular(28),
        // Feed kartlarindaki premium isilti / glow.
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBrand.withValues(alpha: 0.15),
            blurRadius: 25,
            spreadRadius: 2,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profil bilgisinin oldugu ust bar.
              if (!poll.isAnonymous) _PollAuthorRow(authorId: poll.authorId),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  poll.question,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 17,
                    color: AppTheme.primaryText(context),
                  ),
                ),
              ),
              if (isAb)
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // 1. Katman: A/B resimleri - padding yok, alani tam kaplar.
                      Column(
                        children: [
                          Expanded(
                            child: BlurredFitImage(
                              url: poll.optionA?.imageUrl,
                              placeholder: Container(color: AppTheme.pillBackground(context)),
                            ),
                          ),
                          Expanded(
                            child: BlurredFitImage(
                              url: poll.optionB?.imageUrl,
                              placeholder: Container(color: AppTheme.pillBackground(context)),
                            ),
                          ),
                        ],
                      ),
                      // VS arkasindan boydan boya gecen ince cam cizgi.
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
                      // Premium VS rozeti - cam cizginin ONUNDE.
                      const VsBadge(size: 45),
                    ],
                  ),
                )
              else
                Expanded(
                  child: BlurredFitImage(
                    url: poll.optionYes?.imageUrl,
                    placeholder: Container(color: AppTheme.pillBackground(context)),
                  ),
                ),
              // Alt kisimdaki oy oranlari ve favori butonu bolumu.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: PollResultBars(
                  poll: effectivePoll,
                  isFavorited: effectivePoll.isFavorited,
                  onToggleFavorite: _toggleFavorite,
                ),
              ),
            ],
          ),
          if (showSwayledin)
            Positioned(
              top: 16,
              right: 16,
              child: Container(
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
            ),
        ],
      ),
    );
  }
}

/// Sway'i paylasan kullaniciyi gosteren satir: kucuk avatar + kullanici
/// adi. Dokununca ilgili kisinin profiline gidilir - eger paylasan KENDIMIZ
/// isek (kendi Sway'imiz), yeni bir sayfa ACILMAZ, dogrudan alt menudeki
/// Profil sekmesine gecilir (bkz. homeTabIndexProvider).
class _PollAuthorRow extends ConsumerWidget {
  const _PollAuthorRow({required this.authorId});

  final String authorId;

  void _openProfile(BuildContext context, WidgetRef ref) {
    if (authorId == supabase.auth.currentUser?.id) {
      ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProfilePage(userId: authorId)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usernameAsync = ref.watch(usernameProvider(authorId));

    return InkWell(
      onTap: () => _openProfile(context, ref),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(
          children: [
            UserAvatar(userId: authorId, radius: 14),
            const SizedBox(width: 8),
            usernameAsync.when(
              data: (name) => Text(
                '@$name',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: AppTheme.primaryText(context),
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
