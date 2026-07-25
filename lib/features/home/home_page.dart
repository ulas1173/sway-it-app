import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import '../home_feed/home_feed_page.dart';
import '../polls/poll_create_page.dart';
import '../profile/profile_page.dart';
import '../swipe/swipe_feed_page.dart';

/// Alt gezinme cubugunun hangi sekmede oldugunu tutan paylasilan durum.
/// HomePage disindaki widget'lar (ornegin kendi profiline dokunan bir
/// kullanici) bu provider'i güncelleyerek YENİ BİR SAYFA ACMADAN dogrudan
/// Profil sekmesine gecebilir - bkz. profileTabIndex sabiti.
final homeTabIndexProvider = StateProvider<int>((ref) => 0);

/// Alt gezinme cubugundaki "Profil" sekmesinin sabit index'i - kendi
/// profiline gidildiginde bu degere gecilir (bkz. UserProfilePage tap
/// yonlendirmesi, home_feed_page.dart / swipe_feed_page.dart).
const profileTabIndex = 3;

/// Uygulamanin ana iskeleti: Kesfet / Sway / Takip / Profil, hepsi ayni
/// seviyede birer sekme (IndexedStack) - "Takip" ayri bir sayfa gibi degil,
/// digerleriyle birebir ayni sekilde aninda gecis yapiyor. Ortada sway
/// olusturmak icin daima gorunen "+" (centerDocked FAB).
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static const _pages = [
    HomeFeedPage(),
    SwipeFeedPage(),
    SwipeFeedPage(followingOnly: true),
    ProfilePage(),
  ];

  void _openCreatePoll(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PollCreatePage()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(homeTabIndexProvider);

    return Scaffold(
      body: IndexedStack(index: index, children: _pages),
      // Not: golge (boxShadow) DecoratedBox'a degil, sadece gradyanli daireye
      // ozel bir SizedBox icine konuyor ki alt navigasyon cubugunun centigine
      // tasip "Sway" sekmesiyle birlesen bulanik/pembe bir parlama olusmasin.
      floatingActionButton: SizedBox(
        width: 60,
        height: 60,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // Prototipteki mercan -> mor gecisli, hafif/premium "+" butonu.
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppTheme.primaryBrand, Color(0xFF8B5CF6)],
            ),
            boxShadow: [
              BoxShadow(color: AppTheme.primaryBrand.withValues(alpha: 0.32), blurRadius: 25, spreadRadius: 0, offset: const Offset(0, 8)),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _openCreatePoll(context),
              child: const Icon(Icons.add, size: 28, color: Colors.white),
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: const _BottomNavArea(),
    );
  }
}

class _BottomNavArea extends ConsumerWidget {
  const _BottomNavArea();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final index = ref.watch(homeTabIndexProvider);
    void select(int i) => ref.read(homeTabIndexProvider.notifier).state = i;
    
    final pillColor = isDark 
        ? Colors.white.withValues(alpha: 0.12) 
        : AppTheme.primaryBrand.withValues(alpha: 0.12);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkCard.withValues(alpha: 0.65) : Colors.white.withValues(alpha: 0.75),
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05),
                width: 0.5,
              ),
            ),
          ),
          child: BottomAppBar(
            shape: const CircularNotchedRectangle(),
            notchMargin: 10,
            elevation: 0,
            color: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            padding: EdgeInsets.zero,
            child: LayoutBuilder(
              builder: (layoutContext, constraints) {
                final w = constraints.maxWidth;
                if (w <= 0) return const SizedBox.shrink();
                
                const centerGap = 80.0; 
                final itemWidth = math.max(0.0, (w - centerGap) / 4);

                double getLeftForIndex(int i) {
                  if (i == 0) return 0;
                  if (i == 1) return itemWidth;
                  if (i == 2) return itemWidth * 2 + centerGap;
                  if (i == profileTabIndex) return itemWidth * 3 + centerGap;
                  return 0;
                }

                return SizedBox(
                  height: 60,
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        left: getLeftForIndex(index),
                        top: 6,
                        bottom: 6,
                        width: itemWidth,
                        child: Center(
                          child: Container(
                            width: 56,
                            decoration: BoxDecoration(
                              color: pillColor,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          SizedBox(
                            width: itemWidth,
                            child: _NavIconButton(
                              icon: Icons.grid_view_outlined,
                              activeIcon: Icons.grid_view_rounded,
                              label: 'Keşfet',
                              isSelected: index == 0,
                              onTap: () => select(0),
                              isDark: isDark,
                            ),
                          ),
                          SizedBox(
                            width: itemWidth,
                            child: _NavIconButton(
                              icon: Icons.swipe_outlined,
                              activeIcon: Icons.swipe,
                              label: 'Sway',
                              isSelected: index == 1,
                              onTap: () => select(1),
                              isDark: isDark,
                            ),
                          ),
                          const SizedBox(width: centerGap),
                          SizedBox(
                            width: itemWidth,
                            child: _NavIconButton(
                              icon: Icons.people_outline,
                              activeIcon: Icons.people,
                              label: 'Takip',
                              isSelected: index == 2,
                              onTap: () => select(2),
                              isDark: isDark,
                            ),
                          ),
                          SizedBox(
                            width: itemWidth,
                            child: _NavIconButton(
                              icon: Icons.person_outline,
                              activeIcon: Icons.person,
                              label: 'Profil',
                              isSelected: index == profileTabIndex,
                              onTap: () => select(profileTabIndex),
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppTheme.primaryBrand : (isDark ? AppTheme.darkSecondaryText : Colors.grey.shade500);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.85, end: 1.0).animate(
                      CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
                    ),
                    child: child,
                  ),
                );
              },
              child: Icon(
                isSelected ? activeIcon : icon,
                key: ValueKey<bool>(isSelected),
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 300),
              style: GoogleFonts.inter(
                fontSize: 10,
                color: color,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}
