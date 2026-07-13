import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_providers.dart';
import '../home_feed/home_feed_page.dart';
import '../polls/poll_create_page.dart';
import '../preferences/category_preferences_page.dart';
import '../profile/profile_page.dart';
import '../swipe/swipe_feed_page.dart';

/// GECICI test sayfasi: kayit/giris akisinin gercekten calisip calismadigini
/// dogrulamak icin. Wallet/coin gosterimi gibi ek katmanlar kasten cikarildi.
/// Test onaylandiktan sonra bu sayfa asil HomePage icerigiyle degistirilecek.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SwayUp'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'İlgi alanların',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CategoryPreferencesPage()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profilim',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ProfilePage()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Çıkış yap',
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Giriş yapıldı',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.grid_view),
              label: const Text('Keşfet (Grid)'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HomeFeedPage()),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.swipe),
              label: const Text('Sway (Swipe)'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SwipeFeedPage()),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Anket Oluştur'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PollCreatePage()),
        ),
      ),
    );
  }
}
