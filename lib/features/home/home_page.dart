import 'package:flutter/material.dart';

import '../following/following_feed_page.dart';
import '../home_feed/home_feed_page.dart';
import '../polls/poll_create_page.dart';
import '../profile/profile_page.dart';
import '../swipe/swipe_feed_page.dart';

/// Uygulamanin ana iskeleti: alt gezinme cubugunda Kesfet / Sway / Profil +
/// ortada anket olusturmak icin "+" (centerDocked FAB) ve onun yaninda
/// Takip Ettiklerim kisayolu.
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
    ProfilePage(),
  ];

  void _select(int index) => setState(() => _index = index);

  void _openCreatePoll() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PollCreatePage()),
    );
  }

  void _openFollowing() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FollowingFeedPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreatePoll,
        shape: const CircleBorder(),
        tooltip: 'Sway Ekle',
        child: const Icon(Icons.add, size: 32),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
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
              isSelected: false,
              onTap: _openFollowing,
            ),
            _NavIconButton(
              icon: Icons.person_outline,
              activeIcon: Icons.person,
              label: 'Profil',
              isSelected: _index == 2,
              onTap: () => _select(2),
            ),
          ],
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
    final color = isSelected
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? activeIcon : icon, color: color, size: 22),
            const SizedBox(height: 1),
            Text(label, style: TextStyle(fontSize: 10, color: color)),
          ],
        ),
      ),
    );
  }
}
