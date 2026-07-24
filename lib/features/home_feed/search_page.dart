import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/search/recent_search_repository.dart';
import '../../core/search/search_repository.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/profile.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';
import 'home_feed_page.dart';

/// Yazarken agi bosuna doldurmamak icin sorgu onaylanmadan bekletilen sure.
const _searchDebounceDuration = Duration(milliseconds: 400);

/// Bir profile gidilir: eger tiklanan KENDI profilimizse yeni bir sayfa
/// ACILMAZ, dogrudan alt menudeki Profil sekmesine gecilir; baskasiysa
/// eskisi gibi yeni sayfada acilir. Her iki durumda da (Instagram'daki gibi)
/// profil "Onceki Aramalar" gecmisine eklenir.
void _openProfile(BuildContext context, WidgetRef ref, Profile profile) {
  ref.read(recentSearchesProvider.notifier).addSearch(profile);

  if (profile.id == supabase.auth.currentUser?.id) {
    ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => ProfilePage(userId: profile.id)),
  );
}

/// Kesfet sayfasindaki arama: hem kullanicilari hem de swayleri tarar,
/// sonuclar birbirine karismasin diye Kullanicilar / Sway'ler sekmeleriyle
/// ayristirilir (mevcut Profil sayfasindaki sekme deseniyle uyumlu).
/// Arama gercek zamanli calisir ama debounce ile - her tus vurusunda degil,
/// kullanici yazmayi biraktiktan bir sure sonra sorgu gonderilir.
///
/// Arama kutusu bosken (Instagram'daki gibi) "Onceki Aramalar" gecmisi
/// gosterilir - bkz. _RecentSearchesView.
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
    // Arama kutusu bos/dolu durumuna gore ANINDA (debounce beklemeden)
    // "Onceki Aramalar" <-> sonuc sekmeleri gecisini tetiklemek ve carpi
    // (temizle) butonunu gostermek/gizlemek icin.
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() => setState(() {});

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(_searchDebounceDuration, () {
      ref.read(searchQueryProvider.notifier).state = value;
    });
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    ref.read(searchQueryProvider.notifier).state = '';
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = _controller.text.trim().isNotEmpty;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        // Instagram tarzi modern AppBar: eski varsayilan geri butonunun
        // yanlislikla beyaz/kut bir arka plan alip arama kutusuyla ust
        // uste binmesi sorunu, leading'i ACIKCA (seffaf zeminli) kendimiz
        // tanimlayarak ve titleSpacing'i sifirlayarak kokten cozuluyor.
        appBar: AppBar(
          titleSpacing: 0,
          leadingWidth: 44,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppTheme.primaryText(context)),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: _SearchField(controller: _controller, onChanged: _onChanged, onClear: _clear),
        ),
        body: hasQuery ? const _SearchResultsView() : const _RecentSearchesView(),
      ),
    );
  }
}

/// Karanlik modda koyu antrasit (AppTheme.pillBackground -> darkCard),
/// aydinlik modda acik gri zeminli, hafif yuvarlatilmis kenarli "luks"
/// arama kutusu. Ikonlarin arkasindaki hatali beyaz kut arka planlar
/// (varsayilan IconButton splash/highlight) tamamen kaldirildi - hem arama
/// hem temizleme ikonu duz/seffaf zeminde duruyor.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged, required this.onClear});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: AppTheme.pillBackground(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: TextField(
        controller: controller,
        autofocus: true,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: GoogleFonts.inter(fontSize: 15, color: AppTheme.primaryText(context)),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: 'Kullanıcı veya sway ara...',
          hintStyle: GoogleFonts.inter(fontSize: 15, color: AppTheme.secondaryText(context)),
          prefixIcon: Icon(Icons.search, size: 20, color: AppTheme.secondaryText(context)),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close, size: 18, color: AppTheme.secondaryText(context)),
                  onPressed: onClear,
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}

/// Arama kutusu bosken (Instagram'daki gibi) daha once tiklanan
/// profillerin listesini gosterir. Her satirin sagindaki çarpı (X)
/// butonuyla o kisi tek tek gecmisten silinebilir.
class _RecentSearchesView extends ConsumerWidget {
  const _RecentSearchesView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentAsync = ref.watch(recentSearchesProvider);

    return recentAsync.when(
      data: (profiles) {
        if (profiles.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Kullanıcı adı veya sway sorusu yazarak aramaya başla.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.secondaryText(context)),
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(top: 8),
          // ilk satir baslik ("Onceki Aramalar"), sonrasi profiller.
          itemCount: profiles.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  'Önceki Aramalar',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
              );
            }
            final profile = profiles[index - 1];
            return ListTile(
              leading: UserAvatar(userId: profile.id, radius: 20),
              title: Text(
                profile.username,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppTheme.primaryText(context),
                ),
              ),
              trailing: IconButton(
                icon: Icon(Icons.close, size: 18, color: AppTheme.secondaryText(context)),
                tooltip: 'Geçmişten kaldır',
                onPressed: () => ref.read(recentSearchesProvider.notifier).removeSearch(profile.id),
              ),
              onTap: () => _openProfile(context, ref, profile),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: Text('Yüklenemedi', style: TextStyle(color: AppTheme.secondaryText(context))),
      ),
    );
  }
}

/// Sorgu doluyken gosterilen Kullanicilar / Sway'ler sekmeli sonuc govdesi.
class _SearchResultsView extends StatelessWidget {
  const _SearchResultsView();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const TabBar(
          tabs: [
            Tab(text: 'Kullanıcılar'),
            Tab(text: 'Sway\'ler'),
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
          return Center(
            child: Text('Eşleşen kullanıcı yok.', style: TextStyle(color: AppTheme.secondaryText(context))),
          );
        }
        return ListView.builder(
          itemCount: profiles.length,
          itemBuilder: (context, index) {
            final profile = profiles[index];
            return ProfileListTile(
              profile: profile,
              onTap: () => _openProfile(context, ref, profile),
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
          return Center(
            child: Text('Eşleşen sway yok.', style: TextStyle(color: AppTheme.secondaryText(context))),
          );
        }
        // Ayni kare grid gorunumunu (PollGrid) kullaniyoruz - Kesfet
        // gridiyle aynen dokunulunca SwipeFeedPage'e geciliyor, boylece
        // arama sonuclarindan da kesintisiz sway'lemeye baslanabiliyor.
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: PollGrid(
            polls: polls,
            onRefresh: () async {
              ref.invalidate(pollSearchResultsProvider);
              await ref.read(pollSearchResultsProvider.future);
            },
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Aranamadı: $e')),
    );
  }
}
