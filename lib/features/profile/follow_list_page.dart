import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/profile/follow_repository.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import '../../models/profile.dart';
import '../home/home_page.dart';
import 'profile_page.dart';

enum FollowListMode { followers, following }

/// Takipci veya Takip Edilen sayacina dokununca acilan liste sayfasi.
/// Buyuk kullanici sayilarinda performansli kalmasi icin FollowRepository'nin
/// getFollowers/getFollowing metotlariyla SAYFALI (lazy loading) sekilde
/// veri ceker - liste sonuna yaklasildiginda otomatik olarak bir sonraki
/// sayfa istenir (bkz. _ScrollController listener).
class FollowListPage extends ConsumerStatefulWidget {
  const FollowListPage({super.key, required this.userId, required this.mode});

  final String userId;
  final FollowListMode mode;

  @override
  ConsumerState<FollowListPage> createState() => _FollowListPageState();

  static void show(BuildContext context, {required String userId, required FollowListMode mode}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (_) => FollowListPage(userId: userId, mode: mode),
    );
  }
}

class _FollowListPageState extends ConsumerState<FollowListPage> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _searchQuery = '';
  
  final List<Profile> _profiles = [];
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _isLoadingMore) return;
    // Listenin sonuna 300px kalinca bir sonraki sayfayi onceden istiyoruz -
    // kullanici tam dibe vurmadan kesintisiz kaydirma hissi icin.
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      _loadMore();
    }
  }

  void _onSearchChanged(String value) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = value.trim();
        _profiles.clear();
        _hasMore = true;
        _error = null;
      });
      _loadMore();
    });
    // Trigger build immediately to show clear button
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore) return;
    setState(() {
      _isLoadingMore = true;
      _error = null;
    });

    try {
      final repo = ref.read(followRepositoryProvider);
      final page = widget.mode == FollowListMode.followers
          ? await repo.getFollowers(widget.userId, offset: _profiles.length, searchQuery: _searchQuery)
          : await repo.getFollowing(widget.userId, offset: _profiles.length, searchQuery: _searchQuery);

      if (!mounted) return;
      setState(() {
        _profiles.addAll(page);
        _hasMore = page.length == followListPageSize;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.mode == FollowListMode.followers ? 'Takipçiler' : 'Takip Edilenler';

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      maxChildSize: 0.9,
      minChildSize: 0.5,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Çekme çubuğu (Drag handle)
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Başlık
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryText(context),
                  ),
                ),
              ),
              // Arama çubuğu
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: _buildSearchField(),
              ),
              Divider(height: 1, color: AppTheme.hairline(context)),
              // Liste
              Expanded(child: _buildBody(scrollController)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchField() {
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: AppTheme.pillBackground(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        textInputAction: TextInputAction.search,
        style: GoogleFonts.inter(fontSize: 15, color: AppTheme.primaryText(context)),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: 'Profil ara...',
          hintStyle: GoogleFonts.inter(fontSize: 15, color: AppTheme.secondaryText(context)),
          prefixIcon: Icon(Icons.search, size: 20, color: AppTheme.primaryText(context).withValues(alpha: 0.5)),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close, size: 18, color: AppTheme.secondaryText(context)),
                  onPressed: _clearSearch,
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }

  Widget _buildBody(ScrollController scrollController) {
    if (_profiles.isEmpty && _isLoadingMore) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_profiles.isEmpty && _error != null) {
      return Center(child: Text('Yüklenemedi: $_error'));
    }
    if (_profiles.isEmpty) {
      if (_searchQuery.isNotEmpty) {
        return const Center(child: Text('Sonuç bulunamadı.', style: TextStyle(color: Colors.grey)));
      }
      final emptyText = widget.mode == FollowListMode.followers
          ? 'Henüz takipçisi yok.'
          : 'Henüz kimseyi takip etmiyor.';
      return Center(child: Text(emptyText, style: const TextStyle(color: Colors.grey)));
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification scrollInfo) {
        if (!_hasMore || _isLoadingMore) return false;
        if (scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 300) {
          _loadMore();
        }
        return false;
      },
      child: ListView.builder(
        controller: scrollController,
        itemCount: _profiles.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _profiles.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          final profile = _profiles[index];
          return ProfileListTile(
            profile: profile,
            // Listedeki kendi profilimize dokunulursa yeni bir sayfa ACMADAN
            // dogrudan alt menudeki Profil sekmesine geciyoruz.
            onTap: () {
              Navigator.of(context).pop(); // Close the bottom sheet first
              if (profile.id == supabase.auth.currentUser?.id) {
                ref.read(homeTabIndexProvider.notifier).state = profileTabIndex;
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfilePage(userId: profile.id)),
              );
            },
          );
        },
      ),
    );
  }
}
