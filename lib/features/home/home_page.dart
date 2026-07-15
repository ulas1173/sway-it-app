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
/// digerleriyle birebir ayni sekilde aninda gecis yapiyor. Ortada anket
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final index = ref.watch(homeTabIndexProvider);
    void select(int i) => ref.read(homeTabIndexProvider.notifier).state = i;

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
              colors: [AppTheme.coral, Color(0xFF8B5CF6)],
            ),
            boxShadow: [
              BoxShadow(color: AppTheme.coral.withValues(alpha: 0.32), blurRadius: 25, spreadRadius: 0, offset: const Offset(0, 8)),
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
      bottomNavigationBar: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              // Koyu modda: OLED zeminden derin antrasit gri (darkCard) ile
              // AYRISAN ama kenarliksiz bir yuzey - "kut cizgi" yerine
              // derinlik hissi golge ile veriliyor. Aydinlik modda ise
              // prototipe uygun sekilde TAM beyaz (Colors.white) - ana
              // zeminden (lightBackground) net bir sekilde ayrisir + cok
              // hafif/yumusak bir golge.
              color: isDark ? AppTheme.darkCard : Colors.white,
              boxShadow: isDark
                  ? const [
                      BoxShadow(color: Color(0x33000000), blurRadius: 20, offset: Offset(0, -4)),
                    ]
                  : AppTheme.softShadow,
            ),
            child: BottomAppBar(
              shape: const CircularNotchedRectangle(),
              notchMargin: 10,
              elevation: 0,
              color: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NavIconButton(
                    icon: Icons.grid_view_outlined,
                    activeIcon: Icons.grid_view_rounded,
                    label: 'Keşfet',
                    isSelected: index == 0,
                    onTap: () => select(0),
                  ),
                  _NavIconButton(
                    icon: Icons.swipe_outlined,
                    activeIcon: Icons.swipe,
                    label: 'Sway',
                    isSelected: index == 1,
                    onTap: () => select(1),
                  ),
                  const SizedBox(width: 48), // ortadaki + butonuna yer acar
                  _NavIconButton(
                    icon: Icons.people_outline,
                    activeIcon: Icons.people,
                    label: 'Takip',
                    isSelected: index == 2,
                    onTap: () => select(2),
                  ),
                  _NavIconButton(
                    icon: Icons.person_outline,
                    activeIcon: Icons.person,
                    label: 'Profil',
                    isSelected: index == profileTabIndex,
                    onTap: () => select(profileTabIndex),
                  ),
                ],
              ),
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
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Aktif ikon: ana tema rengi (coral). Inaktif ikon: okunakli gri -
    // koyu modda darkSecondaryText (#8E8E93), aydinlik modda standart gri.
    final color = isSelected ? AppTheme.coral : (isDark ? AppTheme.darkSecondaryText : Colors.grey.shade400);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? activeIcon : icon, color: color, size: 23),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 10,
                color: color,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
