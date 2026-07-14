import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_theme.dart';
import '../wallet/wallet_providers.dart';

/// A/B karşılaştırma kartlarında iki görsel arasında görünen dairesel "VS"
/// rozeti: prototipteki gibi sade beyaz daire, yumuşak gölge ve gri-mavi
/// kalın "VS" yazısı.
class VsBadge extends StatelessWidget {
  const VsBadge({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 3))],
      ),
      alignment: Alignment.center,
      child: Text(
        'VS',
        style: TextStyle(
          color: const Color(0xFF9AA5B4),
          fontWeight: FontWeight.w900,
          fontSize: size * 0.34,
          letterSpacing: 0.5,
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
            color: Colors.white.withOpacity(opacity),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: Colors.white.withOpacity(0.3)),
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
                  style: TextStyle(
                    color: AppTheme.emerald,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              balanceAsync.when(
                data: (value) => Text(
                  '${value ?? 0}',
                  style: const TextStyle(color: AppTheme.slate900, fontWeight: FontWeight.w800, fontSize: 14),
                ),
                loading: () => const SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.amber),
                ),
                error: (_, __) => const Icon(Icons.error_outline, size: 13, color: AppTheme.slate900),
              ),
            ],
          ),
        ),
      ),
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
          colors: [AppTheme.coral, AppTheme.skyBlue],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(Icons.trending_up_rounded, color: Colors.white, size: size * 0.62),
    );
  }
}
