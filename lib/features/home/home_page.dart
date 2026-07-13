import 'package:flutter/material.dart';

import '../home_feed/home_feed_page.dart';
import '../polls/poll_create_page.dart';
import '../profile/profile_page.dart';
import '../swipe/swipe_feed_page.dart';

/// Uygulamanin ana iskeleti: alt gezinme cubugu ile Kesfet / Sway / Profil
/// sekmeleri arasinda gecis, artı anket olusturma icin her zaman gorunen FAB.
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), label: 'Keşfet'),
          NavigationDestination(icon: Icon(Icons.swipe_outlined), label: 'Sway'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profil'),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Anket Oluştur',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PollCreatePage()),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}
