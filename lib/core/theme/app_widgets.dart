import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme.dart';
import '../../models/profile.dart';
import '../profile/profile_providers.dart';
import '../wallet/wallet_providers.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/cupertino.dart';

/// Tüm uygulamada kullanılacak, markaya uygun (primaryBrand renkli)
/// Instagram tarzı "aşağı iterek yenileme" (pull-to-refresh) sliver bileşeni.
class SwayRefreshControl extends StatelessWidget {
  const SwayRefreshControl({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return CupertinoSliverRefreshControl(
      onRefresh: onRefresh,
      builder: (context, refreshState, pulledExtent, refreshTriggerPullDistance, refreshIndicatorExtent) {
        final percentage = (pulledExtent / refreshTriggerPullDistance).clamp(0.0, 1.0);
        return Container(
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.only(bottom: 16),
          child: refreshState == RefreshIndicatorMode.drag || refreshState == RefreshIndicatorMode.armed
              ? CupertinoActivityIndicator.partiallyRevealed(
                  progress: percentage,
                  radius: 14,
                  color: AppTheme.primaryBrand,
                )
              : const CupertinoActivityIndicator(
                  radius: 14,
                  color: AppTheme.primaryBrand,
                ),
        );
      },
    );
  }
}

/// "Letterbox Blur" görsel widget'ı: WhatsApp Durum / Instagram Stories
/// tarzında, farklı en-boy oranındaki fotoğrafları kırpmadan gösterir.
class BlurredFitImage extends StatelessWidget {
  const BlurredFitImage({
    super.key,
    required this.url,
    this.placeholder,
    this.blurSigma = 22.0,
    this.darkenOpacity = 0.18,
  });

  final String? url;
  final Widget? placeholder;
  final double blurSigma;
  final double darkenOpacity;

  @override
  Widget build(BuildContext context) {
    final fallback = placeholder ?? Container(color: AppTheme.pillBackground(context));

    if (url == null || url!.isEmpty) {
      return fallback;
    }

    // ONEMLI DUZELTME: Iki ayri Image.network(url) cagrisi (biri cover,
    // biri contain) yerine TEK bir ImageProvider olusturup HER IKI katmanda
    // da onu paylasiyoruz. Onceki halde iki ayri Image widget'i, ayni URL
    // icin bagimsiz iki cozumleme/decode zinciri olusturuyordu; bunlardan
    // biri (genellikle "contain" ust katman) bazen sessizce basarisiz
    // olurken digeri (blur alt katman) basariyla yukleniyor ve ekranda
    // SADECE bulanik halinin gorunmesine (ust katmanin hic cikmamasina)
    // yol aciyordu. Tek ImageProvider paylasmak, ikisinin de ayni
    // ImageStream/cache girisini kullanmasini, dolayisiyla ikisinin de
    // birlikte basarili ya da birlikte hatali olmasini garanti eder.
    final imageProvider = CachedNetworkImageProvider(url!);

    // Yükleme sırasında gösterilecek ortak widget (Shimmer yerine sade bir indicator)
    Widget buildLoading(BuildContext context) {
      return Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: AppTheme.primaryBrand,
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // ── Alt katman (Arka Plan Blur) ──────────────────────────────────────
        // ImageFiltered, BackdropFilter'ın aksine yalnızca kendi child'ını
        // blurlar. Böylece Stack içindeki render sırası kesinlikle korunur
        // ve üstteki net görselin (kardeş widget'ın) çizimini ASLA bozmaz.
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Image(
            image: imageProvider,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const SizedBox.shrink();
            },
            errorBuilder: (_, _, _) => fallback,
          ),
        ),
        ColoredBox(color: Colors.black.withValues(alpha: darkenOpacity)),

        // ── Üst katman (Net Görsel) ─────────────────────────────────────────
        // Ayni imageProvider'i kullaniyor - alt katman basariliysa bu da
        // basarili olur (ayni cache girisinden okur, ikinci bir network
        // istegi atmaz).
        Image(
          image: imageProvider,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return buildLoading(context);
          },
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
          // Üst katman hata durumunda boşluk döner (zira alt katman fallback gösteriyor).
        ),
      ],
    );
  }
}

/// A/B karşılaştırma kartlarında iki görsel arasında görünen dairesel "VS"
/// rozeti: buzlu cam (frosted glass) efektli. Aydınlık modda yarı saydam
/// beyaz zemin; koyu modda (görsellerin üzerinde "düz gri daire" gibi
/// görünmemesi için) yarı saydam SİYAH zemin + beyaz kenarlık + saf beyaz,
/// kalın, hafif gölgeli metin - Apple tarzı gerçek bir cam yapısı.
class VsBadge extends StatelessWidget {
  const VsBadge({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 2),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark ? Colors.black.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.4),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.5) : Colors.black.withValues(alpha: 0.2),
              width: 1.5,
            ),
            boxShadow: AppTheme.softShadowSmall,
          ),
          child: Text(
            'VS',
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
              fontWeight: FontWeight.bold,
              fontSize: 16,
              shadows: isDark ? const [Shadow(color: Colors.black54, blurRadius: 4)] : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Buzlu cam (glassmorphism) efektli kart: yarı saydam, bulanık arka planlı
/// konteyner. Koyu görsellerin/renklerin üzerinde metin okunabilirliğini
/// korurken modern/canlı bir görünüm sağlar.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding = const EdgeInsets.all(16),
    this.opacity = 0.18,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsets padding;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// AppBar'larda gösterilen, kullanıcının canlı SwayCoin bakiyesini gösteren
/// küçük rozet: krem/kehribar zeminli hap, içinde beyaz daire üstünde
/// yeşil "$" ikonu ve koyu renkli kalın bakiye yazısı.
class SwayCoinIcon extends StatelessWidget {
  final double size;
  const SwayCoinIcon({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.amber, // UI'ı yormayan düz, tek renk amber
      ),
      alignment: Alignment.center,
      child: Text(
        'S',
        style: GoogleFonts.baloo2(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.65,
          height: 1.1,
        ),
      ),
    );
  }
}

class CoinBalanceChip extends ConsumerWidget {
  const CoinBalanceChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(walletBalanceProvider);

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          decoration: BoxDecoration(
            color: AppTheme.pillBackground(context), // UI ile tam uyumlu sekme arkaplanı
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SwayCoinIcon(size: 24),
              const SizedBox(width: 6),
              balanceAsync.when(
                data: (value) => Text(
                  '${value ?? 0}',
                  style: GoogleFonts.inter(
                    color: AppTheme.primaryText(context), 
                    fontWeight: FontWeight.w700, 
                    fontSize: 14,
                  ),
                ),
                loading: () => const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.amber),
                ),
                error: (_, _) => Icon(Icons.error_outline, size: 14, color: AppTheme.secondaryText(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kullanicinin profil fotografini gosteren dairesel avatar: `avatar_url`
/// varsa agdan yuklenir, yoksa uygulamanin her yerinde kullanilan varsayilan
/// kisi ikonu placeholder'i gosterilir. Ust bardaki profil ikonu, Profil
/// sayfasi ve Profili Duzenle sayfasi hepsi bu widget'i kullanir - boylece
/// bir yerde guncellenen fotograf hepsinde ayni anda yansir.
class UserAvatar extends ConsumerWidget {
  const UserAvatar({super.key, required this.userId, this.radius = 16, this.iconSize});

  final String userId;
  final double radius;

  /// Belirtilmezse radius'a gore orantili bir ikon boyutu kullanilir.
  final double? iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final profileAsync = ref.watch(profileProvider(userId));
    final avatarUrl = profileAsync.valueOrNull?.avatarUrl;
    final resolvedIconSize = iconSize ?? radius * 1.125;

    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primary.withValues(alpha: 0.15),
      backgroundImage: avatarUrl != null ? CachedNetworkImageProvider(avatarUrl) : null,
      child: avatarUrl == null
          ? Icon(Icons.person, size: resolvedIconSize, color: scheme.primary)
          : null,
    );
  }
}

/// Uygulama logosu: köşeleri yuvarlatılmış, mercandan-gök mavisine geçişli
/// gradyan kare üzerinde beyaz bir yükseliş oku. AppBar başlıklarında marka
/// adının yanında kullanılır.
class SwayLogo extends StatelessWidget {
  const SwayLogo({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/icon/sway_logo.svg',
      width: size,
      height: size,
    );
  }
}

/// Bir kullaniciyi tek satirda temsil eden ortak satir: avatar + kullanici
/// adi. Arama sonuclarinda ve Takipci/Takip Edilen listelerinde AYNI
/// gorunumu paylasir - kod tekrarini onlemek icin burada tek yerden yonetilir.
class ProfileListTile extends StatelessWidget {
  const ProfileListTile({super.key, required this.profile, required this.onTap});

  final Profile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: UserAvatar(userId: profile.id, radius: 20),
      title: Text(
        profile.username,
        style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14, color: AppTheme.primaryText(context)),
      ),
    );
  }
}

/// Ortak onay diyaloğu (Sway'i silme, Kullanıcı engelleme vb.)
class AppConfirmDialog extends StatelessWidget {
  const AppConfirmDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.accentColor,
    this.isLoading = false,
    this.onConfirm,
  });

  final IconData icon;
  final String title;
  final String message;
  final String confirmLabel;
  final Color accentColor;
  final bool isLoading;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: isDark ? AppTheme.darkCardElevated : Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withValues(alpha: 0.12),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: accentColor, size: 28),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                height: 1.45,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: isLoading ? null : () => Navigator.of(context).pop(false),
                      child: Text(
                        'Vazgeç',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : Colors.black54,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: isLoading ? null : (onConfirm ?? () => Navigator.of(context).pop(true)),
                      child: isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              confirmLabel,
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

