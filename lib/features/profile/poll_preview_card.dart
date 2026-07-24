import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/polls/favorite_repository.dart';
import '../../core/polls/home_feed_provider.dart';
import '../../core/polls/poll_providers.dart';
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

  bool _isDeletingPoll = false;

  /// Profil onizleme karti uzerindeki kendi swayini siler (soft delete).
  Future<void> _handleDeletePoll() async {
    if (_isDeletingPoll) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceCard(context),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          "Sway'i Sil",
          style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 17, color: AppTheme.primaryText(context)),
        ),
        content: Text(
          "Bu sway'i sildiğinizde geri alamazsınız, oylar ve yorumlar da kaybolur. Emin misiniz?",
          style: GoogleFonts.inter(fontSize: 14, height: 1.5, color: AppTheme.secondaryText(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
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
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Sil', style: TextStyle(color: AppTheme.actionCoral)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    _isDeletingPoll = true;
    try {
      await ref.read(pollRepositoryProvider).deletePoll(_poll.id);
      if (!mounted) return;

      // Onizleme sayfasini kapat
      Navigator.of(context).pop();

      // Feed provider'larini gecersiz kil
      final userId = supabase.auth.currentUser?.id;
      if (userId != null) {
        ref.invalidate(createdPollsProvider(userId));
        ref.invalidate(favoritedPollsProvider(userId));
        ref.invalidate(voteHistoryProvider(userId));
      }
      ref.invalidate(homeFeedProvider);

      ScaffoldMessenger.of(context).showSnackBar(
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
              // Profil bilgisinin oldugu ust bar (anonim swaylerde de gorunur).
              _PollAuthorRow(
                poll: poll,
                onDelete: poll.authorId == supabase.auth.currentUser?.id
                    ? _handleDeletePoll
                    : null,
              ),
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
/// adi + (kendi swayiyse) uc nokta silme menusu. Dokununca ilgili kisinin
/// profiline gidilir.
class _PollAuthorRow extends ConsumerWidget {
  const _PollAuthorRow({required this.poll, this.onDelete});

  final Poll poll;

  /// Dolu ise bu satirda silme menusu gosterilir (sadece kendi swayleri icin).
  final VoidCallback? onDelete;

  void _openProfile(BuildContext context, WidgetRef ref) {
    if (poll.isAnonymous) return;
    if (poll.authorId == supabase.auth.currentUser?.id) {
      ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProfilePage(userId: poll.authorId)),
    );
  }

  void _showDeleteSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surfaceCard(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: AppTheme.actionCoral),
                title: Text(
                  'Bu sway\'i sil',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.actionCoral,
                  ),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onDelete?.call();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwnSway = poll.authorId == supabase.auth.currentUser?.id;
    final isAnonymous = poll.isAnonymous;
    final usernameAsync = isAnonymous ? null : ref.watch(usernameProvider(poll.authorId));

    return InkWell(
      onTap: (!isAnonymous && poll.authorUsername != null) ? () => _openProfile(context, ref) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
        child: Row(
          children: [
            isAnonymous
                ? CircleAvatar(
                    radius: 14,
                    backgroundColor: AppTheme.primaryBrand.withValues(alpha: 0.12),
                    child: Icon(Icons.person, size: 15, color: AppTheme.primaryBrand),
                  )
                : UserAvatar(userId: poll.authorId, radius: 14),
            const SizedBox(width: 8),
            Expanded(
              child: isAnonymous
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Anonim',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppTheme.primaryText(context),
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
                    )
                  : usernameAsync?.when(
                        data: (name) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                '@$name',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: AppTheme.primaryText(context),
                                ),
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
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                      ) ??
                      const SizedBox.shrink(),
            ),
            // Sadece KENDI swayinde gosterilen uc nokta menusu.
            // Baskasinin swayinde hic render edilmez (yer kaplamaz).
            if (isOwnSway && onDelete != null)
              SizedBox(
                width: 32,
                height: 32,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert,
                    size: 18,
                    color: AppTheme.secondaryText(context),
                  ),
                  tooltip: 'Sway seçenekleri',
                  onPressed: () => _showDeleteSheet(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
