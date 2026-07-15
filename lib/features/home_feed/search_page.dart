import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/search/search_repository.dart';
import '../../core/theme/app_widgets.dart';
import '../profile/profile_page.dart';
import 'home_feed_page.dart';

/// Yazarken agi bosuna doldurmamak icin sorgu onaylanmadan bekletilen sure.
const _searchDebounceDuration = Duration(milliseconds: 400);

/// Kesfet sayfasindaki arama: hem kullanicilari hem de anketleri tarar,
/// sonuclar birbirine karismasin diye Kullanicilar / Anketler sekmeleriyle
/// ayristirilir (mevcut Profil sayfasindaki sekme deseniyle uyumlu).
/// Arama gercek zamanli calisir ama debounce ile - her tus vurusunda degil,
/// kullanici yazmayi biraktiktan bir sure sonra sorgu gonderilir.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    // Onceki bir arama oturumundan kalan sorguyu temizle - aksi halde bos
    // gorunen arama kutusuyla eski sonuclar tutarsiz bir sekilde gorunur.
    Future.microtask(() => ref.read(searchQueryProvider.notifier).state = '');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(_searchDebounceDuration, () {
      ref.read(searchQueryProvider.notifier).state = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 8,
          title: TextField(
            controller: _controller,
            autofocus: true,
            onChanged: _onChanged,
            decoration: const InputDecoration(
              hintText: 'Kullanıcı veya anket ara...',
              border: InputBorder.none,
            ),
          ),
        ),
        body: query.trim().isEmpty
            ? const Center(
                child: Text('Kullanıcı adı veya anket sorusu yazarak aramaya başla.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
              )
            : Column(
                children: [
                  const TabBar(
                    tabs: [
                      Tab(text: 'Kullanıcılar'),
                      Tab(text: 'Anketler'),
                    ],
                  ),
                  const Expanded(
                    child: TabBarView(
                      children: [
                        _UserResultsTab(),
                        _PollResultsTab(),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _UserResultsTab extends ConsumerWidget {
  const _UserResultsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(userSearchResultsProvider);

    return resultsAsync.when(
      data: (profiles) {
        if (profiles.isEmpty) {
          return const Center(child: Text('Eşleşen kullanıcı yok.', style: TextStyle(color: Colors.grey)));
        }
        return ListView.builder(
          itemCount: profiles.length,
          itemBuilder: (context, index) {
            final profile = profiles[index];
            return ProfileListTile(
              profile: profile,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfilePage(userId: profile.id)),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Aranamadı: $e')),
    );
  }
}

class _PollResultsTab extends ConsumerWidget {
  const _PollResultsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(pollSearchResultsProvider);

    return resultsAsync.when(
      data: (polls) {
        if (polls.isEmpty) {
          return const Center(child: Text('Eşleşen anket yok.', style: TextStyle(color: Colors.grey)));
        }
        // Ayni kare grid gorunumunu (PollGrid) kullaniyoruz - Kesfet
        // gridiyle aynen dokunulunca SwipeFeedPage'e geciliyor, boylece
        // arama sonuclarindan da kesintisiz sway'lemeye baslanabiliyor.
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: PollGrid(polls: polls),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Aranamadı: $e')),
    );
  }
}
