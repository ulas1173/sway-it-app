import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/categories/category_preference_repository.dart';
import '../../core/categories/category_providers.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/category.dart';

class CategoryPreferencesPage extends ConsumerStatefulWidget {
  const CategoryPreferencesPage({super.key});

  @override
  ConsumerState<CategoryPreferencesPage> createState() => _CategoryPreferencesPageState();
}

class _CategoryPreferencesPageState extends ConsumerState<CategoryPreferencesPage> {
  Set<String> _selected = {};
  bool _loaded = false;
  bool _isSaving = false;

  late final String _userId = supabase.auth.currentUser!.id;

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('İlgi Alanların')),
      body: categoriesAsync.when(
        data: (categories) {
          if (!_loaded) {
            return FutureBuilder<Set<String>>(
              future: ref.read(categoryPreferenceRepositoryProvider).getPreferences(_userId),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                _selected = Set.of(snapshot.data!);
                _loaded = true;
                return _buildBody(categories);
              },
            );
          }
          return _buildBody(categories);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Kategoriler yüklenemedi: $e')),
      ),
    );
  }

  Widget _buildBody(List<AppCategory> categories) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Icon(Icons.tune, color: AppTheme.primaryBrand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Swipe akışında öncelikle görmek istediğin kategorileri seç. '
                  'Hiçbirini seçmezsen tüm kategoriler eşit sırayla gösterilir.',
                  style: TextStyle(
                    color: AppTheme.secondaryText(context),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((category) {
                final isSelected = _selected.contains(category.id);
                return FilterChip(
                  label: Text(category.name),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : (isDark ? Colors.white : AppTheme.lightInk),
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
                  selected: isSelected,
                  showCheckmark: false,
                  selectedColor: AppTheme.primaryBrand,
                  backgroundColor: isDark ? AppTheme.darkCardElevated : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: isSelected
                          ? AppTheme.primaryBrand
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.grey.shade300),
                    ),
                  ),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _selected.add(category.id);
                    } else {
                      _selected.remove(category.id);
                    }
                  }),
                );
              }).toList(),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryBrand,
                foregroundColor: Colors.white,
                side: BorderSide.none, // To override any dark mode border
              ),
              onPressed: _isSaving ? null : _handleSave,
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Kaydet'),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleSave() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(categoryPreferenceRepositoryProvider).setPreferences(_userId, _selected);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Tercihler kaydedildi')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
