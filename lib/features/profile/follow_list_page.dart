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

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: _buildSearchField(),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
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
          prefixIcon: Icon(Icons.search, size: 20, color: AppTheme.secondaryText(context)),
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

  Widget _buildBody() {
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

    return ListView.builder(
      controller: _scrollController,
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
    );
  }
}
