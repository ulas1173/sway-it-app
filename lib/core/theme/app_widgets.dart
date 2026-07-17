import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme.dart';
import '../../models/profile.dart';
import '../profile/profile_providers.dart';
import '../wallet/wallet_providers.dart';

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
            color: const Color(0xFFFFF1D6),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                alignment: Alignment.center,
                child: Text(
                  '\$',
                  style: GoogleFonts.inter(
                    color: AppTheme.emerald,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              balanceAsync.when(
                data: (value) => Text(
                  '${value ?? 0}',
                  style: GoogleFonts.inter(color: AppTheme.lightInk, fontWeight: FontWeight.w600, fontSize: 14),
                ),
                loading: () => const SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.amber),
                ),
                error: (_, _) => const Icon(Icons.error_outline, size: 13, color: AppTheme.lightInk),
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
      backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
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
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primaryBrand, AppTheme.skyBlue],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(Icons.trending_up_rounded, color: Colors.white, size: size * 0.62),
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
