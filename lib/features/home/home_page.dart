import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import '../home_feed/home_feed_page.dart';
import '../polls/poll_create_page.dart';
import '../profile/profile_page.dart';
import '../swipe/swipe_feed_page.dart';

/// Uygulamanin ana iskeleti: Kesfet / Sway / Takip / Profil, hepsi ayni
/// seviyede birer sekme (IndexedStack) - "Takip" ayri bir sayfa gibi degil,
/// digerleriyle birebir ayni sekilde aninda gecis yapiyor. Ortada anket
/// olusturmak icin daima gorunen "+" (centerDocked FAB).
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  static const _pages = [
    HomeFeedPage(),
    SwipeFeedPage(),
    SwipeFeedPage(followingOnly: true),
    ProfilePage(),
  ];

  void _select(int index) => setState(() => _index = index);

  void _openCreatePoll() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PollCreatePage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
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
              onTap: _openCreatePoll,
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
              color: Colors.white.withValues(alpha: 0.72),
              boxShadow: AppTheme.softShadow,
              border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.6), width: 1)),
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
                    isSelected: _index == 0,
                    onTap: () => _select(0),
                  ),
                  _NavIconButton(
                    icon: Icons.swipe_outlined,
                    activeIcon: Icons.swipe,
                    label: 'Sway',
                    isSelected: _index == 1,
                    onTap: () => _select(1),
                  ),
                  const SizedBox(width: 48), // ortadaki + butonuna yer acar
                  _NavIconButton(
                    icon: Icons.people_outline,
                    activeIcon: Icons.people,
                    label: 'Takip',
                    isSelected: _index == 2,
                    onTap: () => _select(2),
                  ),
                  _NavIconButton(
                    icon: Icons.person_outline,
                    activeIcon: Icons.person,
                    label: 'Profil',
                    isSelected: _index == 3,
                    onTap: () => _select(3),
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
    final color = isSelected ? AppTheme.coral : Colors.grey.shade400;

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
