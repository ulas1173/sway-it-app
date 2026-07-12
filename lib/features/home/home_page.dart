import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_providers.dart';

/// GECICI test sayfasi: kayit/giris akisinin gercekten calisip calismadigini
/// dogrulamak icin. Wallet/coin gosterimi gibi ek katmanlar kasten cikarildi.
/// Test onaylandiktan sonra bu sayfa asil HomePage icerigiyle (wallet,
/// swipe destesi vb.) degistirilecek.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SwayUp'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Çıkış yap',
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: const Center(
        child: Text(
          'Giriş yapıldı',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
