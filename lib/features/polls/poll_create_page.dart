import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/categories/category_providers.dart';
import '../../core/polls/poll_providers.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';

class PollCreatePage extends ConsumerStatefulWidget {
  const PollCreatePage({super.key});

  @override
  ConsumerState<PollCreatePage> createState() => _PollCreatePageState();
}

class _PollCreatePageState extends ConsumerState<PollCreatePage> {
  final _formKey = GlobalKey<FormState>();
  final _questionController = TextEditingController();
  final _labelAController = TextEditingController();
  final _labelBController = TextEditingController();

  String _pollType = 'ab'; // 'ab' | 'single'
  String? _selectedCategoryId;
  bool _isAnonymous = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  XFile? _imageA;
  XFile? _imageB;
  XFile? _imageSingle;

  final _picker = ImagePicker();

  @override
  void dispose() {
    _questionController.dispose();
    _labelAController.dispose();
    _labelBController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(void Function(XFile) onPicked) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppTheme.surfaceCard(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Fotoğraf Ekle',
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryText(context),
                ),
              ),
              const SizedBox(height: 24),
              ListTile(
                leading: const Icon(Icons.photo_library, color: AppTheme.primaryBrand),
                title: Text('Galeriden Seç', style: GoogleFonts.outfit(color: AppTheme.primaryText(context))),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: AppTheme.primaryBrand),
                title: Text('Kamera ile Çek', style: GoogleFonts.outfit(color: AppTheme.primaryText(context))),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    // imageQuality: 100 — ImageService.compress() kendi kalite/format
    // parametrelerini uyguluyor; burada ek JPEG encode’u çifte sıkıştırma
    // yapar ve kaliteyi gereksiz yüre düşürür.
    final file = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1920,
      maxHeight: 1920,
    );
    if (file == null) return;

    CroppedFile? croppedFile;
    try {
      croppedFile = await ImageCropper().cropImage(
        sourcePath: file.path,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Fotoğrafı Kırp',
            toolbarColor: AppTheme.primaryBrand,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.original,
            lockAspectRatio: false,
          ),
          IOSUiSettings(
            title: 'Fotoğrafı Kırp',
          ),
        ],
      );
    } catch (e) {
      debugPrint('ImageCropper error: $e');
    }

    if (croppedFile != null && mounted) {
      setState(() => onPicked(XFile(croppedFile!.path)));
    } else if (mounted) {
      // Kırpma işlemi iptal edilirse veya hata verirse orijinal seçilen görseli kullan
      setState(() => onPicked(file));
    }
  }

  bool get _imagesReady => _pollType == 'ab'
      ? (_imageA != null && _imageB != null)
      : _imageSingle != null;

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      setState(() => _errorMessage = 'Lütfen bir kategori seç.');
      return;
    }
    if (!_imagesReady) {
      setState(() => _errorMessage = _pollType == 'ab'
          ? 'Her iki seçenek için de görsel seçmelisin.'
          : 'Bir görsel seçmelisin.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final optionImages = _pollType == 'ab'
          ? {'A': _imageA!, 'B': _imageB!}
          : {'YES': _imageSingle!};

      final optionLabels = _pollType == 'ab'
          ? {
              if (_labelAController.text.trim().isNotEmpty) 'A': _labelAController.text.trim(),
              if (_labelBController.text.trim().isNotEmpty) 'B': _labelBController.text.trim(),
            }
          : null;

      await ref.read(pollRepositoryProvider).createPoll(
            pollType: _pollType,
            question: _questionController.text.trim(),
            categoryId: _selectedCategoryId!,
            isAnonymous: _isAnonymous,
            optionImages: optionImages,
            optionLabels: optionLabels,
          );

      final userId = supabase.auth.currentUser?.id;
      if (userId != null) {
        ref.invalidate(createdPollsProvider(userId));
      }

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Sway oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Sway Oluştur')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            _SectionLabel('Sway Tipi'),
            const SizedBox(height: 10),
            _PollTypeSegmentedControl(
              value: _pollType,
              onChanged: (value) => setState(() {
                if (value == 'single' && _pollType == 'ab') {
                  _imageSingle = _imageA ?? _imageB;
                } else if (value == 'ab' && _pollType == 'single') {
                  _imageA = _imageSingle;
                }
                _pollType = value;
              }),
            ),
            const SizedBox(height: 24),
            _SectionLabel('Kategori'),
            const SizedBox(height: 10),
            categoriesAsync.when(
              data: (categories) {
                return FormField<String>(
                  initialValue: _selectedCategoryId,
                  validator: (v) => _selectedCategoryId == null ? 'Kategori seçmelisin' : null,
                  builder: (FormFieldState<String> field) {
                    final selectedCategory = categories.where((c) => c.id == _selectedCategoryId).firstOrNull;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _BubbleField(
                          padding: EdgeInsets.zero,
                          child: InkWell(
                            onTap: () {
                              _showCategoryBottomSheet(categories, field);
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    selectedCategory?.name ?? 'Bir kategori seç',
                                    style: GoogleFonts.inter(
                                      color: selectedCategory != null ? AppTheme.primaryText(context) : AppTheme.secondaryText(context),
                                      fontSize: 14,
                                      fontWeight: selectedCategory != null ? FontWeight.w500 : FontWeight.w400,
                                    ),
                                  ),
                                  Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.secondaryText(context)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (field.hasError)
                          Padding(
                            padding: const EdgeInsets.only(top: 6, left: 12),
                            child: Text(
                              field.errorText!,
                              style: GoogleFonts.inter(color: AppTheme.carmine, fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              ),
              error: (e, _) => Text('Kategoriler yüklenemedi: $e'),
            ),
            const SizedBox(height: 24),
            _SectionLabel('Soru'),
            const SizedBox(height: 10),
            _BubbleField(
              child: TextFormField(
                controller: _questionController,
                style: GoogleFonts.inter(fontSize: 14, color: AppTheme.primaryText(context), fontWeight: FontWeight.w500),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  hintText: 'Örn: Mezuniyet balosu için hangisi?',
                  hintStyle: GoogleFonts.inter(color: AppTheme.secondaryText(context), fontSize: 14),
                ),
                maxLength: 200,
                maxLines: 2,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Soru gerekli' : null,
              ),
            ),
            const SizedBox(height: 20),
            _SectionLabel('Görseller'),
            const SizedBox(height: 10),
            if (_pollType == 'ab') _buildAbImagePickers() else _buildSingleImagePicker(),
            const SizedBox(height: 20),
            _BubbleField(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Anonim paylaş',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14, color: AppTheme.primaryText(context)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Adın diğer kullanıcılara gösterilmez',
                          style: GoogleFonts.inter(fontSize: 12, color: AppTheme.secondaryText(context), fontWeight: FontWeight.w400),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _isAnonymous,
                    onChanged: (v) => setState(() => _isAnonymous = v),
                    activeThumbColor: AppTheme.primaryBrand,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  _errorMessage!,
                  style: GoogleFonts.inter(color: AppTheme.carmine, fontWeight: FontWeight.w500, fontSize: 13),
                ),
              ),
            _GradientSubmitButton(
              isLoading: _isSubmitting,
              onPressed: _isSubmitting ? null : _handleSubmit,
            ),
          ],
        ),
      ),
    );
  }

  void _showCategoryBottomSheet(List categories, FormFieldState<String> field) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.only(top: 12, bottom: 24),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle bar
                Container(
                  width: 48,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.secondaryText(context).withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Text(
                  'Kategori Seç',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryText(context),
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: categories.length,
                    itemBuilder: (context, index) {
                      final c = categories[index];
                      final isSelected = c.id == _selectedCategoryId;
                      return InkWell(
                        onTap: () {
                          setState(() {
                            _selectedCategoryId = c.id;
                          });
                          field.didChange(c.id);
                          Navigator.pop(context);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                          decoration: BoxDecoration(
                            color: isSelected ? AppTheme.primaryBrand.withValues(alpha: 0.08) : Colors.transparent,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                c.name,
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: isSelected ? AppTheme.primaryBrand : AppTheme.primaryText(context),
                                ),
                              ),
                              if (isSelected)
                                const Icon(Icons.check_circle_rounded, color: AppTheme.primaryBrand, size: 20),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAbImagePickers() {
    return Row(
      children: [
        Expanded(
          child: _ImagePickerTile(
            label: 'A Seçeneği',
            image: _imageA,
            onTap: () => _pickImage((f) => _imageA = f),
            labelController: _labelAController,
            accentColor: AppTheme.actionCoral,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _ImagePickerTile(
            label: 'B Seçeneği',
            image: _imageB,
            onTap: () => _pickImage((f) => _imageB = f),
            labelController: _labelBController,
            accentColor: AppTheme.actionSky,
          ),
        ),
      ],
    );
  }

  Widget _buildSingleImagePicker() {
    return _ImagePickerTile(
      label: 'Görsel',
      image: _imageSingle,
      onTap: () => _pickImage((f) => _imageSingle = f),
    );
  }
}

/// Form bolumleri icin zarif, kucuk harflik agirlikli baslik etiketi.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 15, color: AppTheme.primaryText(context)),
    );
  }
}

/// Yuzey renginin (aydinlikta beyaz, koyuda iOS derin grisi) kullanildigi,
/// yuvarlak koseli, cok yumusak golgeli "hap/bubble" kapsayici - text
/// field'lar, dropdown ve switch satiri gibi form elemanlari icin ortak
/// modern gorunum.
class _BubbleField extends StatelessWidget {
  const _BubbleField({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.softShadowSmall,
      ),
      child: child,
    );
  }
}

/// iOS tarzi, kaydiran (animasyonlu) segmented control: acik gri bir hap
/// zemin uzerinde, secili segmentin altinda beyaz + yumusak golgeli bir
/// kapsul yumusak bir sekilde kayarak konumlanir.
class _PollTypeSegmentedControl extends StatelessWidget {
  const _PollTypeSegmentedControl({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  static const _options = [
    ('ab', 'A / B Karşılaştırma'),
    ('single', 'Tekli (Evet/Hayır)'),
  ];

  @override
  Widget build(BuildContext context) {
    final selectedIndex = _options.indexWhere((o) => o.$1 == value);

    // BÜYÜK HATA DÜZELTMESİ (Red Screen Fix):
    // LayoutBuilder'ın builder fonksiyonu (layout aşaması) içinde Theme.of(context) 
    // çağırmak, Flutter framework'ünde (özellikle yeni versiyonlarda veya yaşam döngüsü 
    // değişikliklerinde) 'Element? ancestor = dependent._parent' exception'ına yol açar.
    // Tüm temaya bağlı renkleri LayoutBuilder'ın DIŞINDA (build aşamasında) çözümlüyoruz.
    final pillBgColor = AppTheme.pillBackground(context);
    final pillSelColor = AppTheme.pillSelected(context);
    final textPrimColor = AppTheme.primaryText(context);
    final textSecColor = AppTheme.secondaryText(context);

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: pillBgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (layoutContext, constraints) {
          final segmentWidth = constraints.maxWidth / _options.length;
          return Stack(
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                alignment: Alignment(-1 + selectedIndex * 2.0, 0),
                child: Container(
                  width: segmentWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: pillSelColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: AppTheme.softShadowSmall,
                  ),
                ),
              ),
              Row(
                children: _options.map((opt) {
                  final isSelected = opt.$1 == value;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(opt.$1),
                      child: Center(
                        child: Text(
                          opt.$2,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? textPrimColor : textSecColor,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Gorsel secme kutusu: seciliyse buyuk, renkli gradyanli ikon dairesi +
/// etiket; secilmisse gorsel onizlemesi + kucuk "duzenle" rozeti. Pruzsuz
/// yuvarlak koseler, beyaz zemin ve yumusak/genis golge ile luks bir kart
/// gorunumu.
class _ImagePickerTile extends StatelessWidget {
  const _ImagePickerTile({
    required this.label,
    required this.image,
    required this.onTap,
    this.labelController,
    this.accentColor,
  });

  final String label;
  final XFile? image;
  final VoidCallback onTap;
  final TextEditingController? labelController;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = accentColor ?? scheme.primary;

    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Container(
            height: 160,
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard(context),
              borderRadius: BorderRadius.circular(24),
              boxShadow: AppTheme.softShadow,
            ),
            child: image == null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [accent, accent.withValues(alpha: 0.72)],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(Icons.add_photo_alternate_rounded, size: 26, color: Colors.white),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.secondaryText(context)),
                        ),
                      ],
                    ),
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        kIsWeb
                            ? Image.network(image!.path, fit: BoxFit.cover)
                            : Image.file(File(image!.path), fit: BoxFit.cover),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), shape: BoxShape.circle),
                            child: const Icon(Icons.edit_rounded, size: 14, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        if (labelController != null) ...[
          const SizedBox(height: 10),
          _BubbleField(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: TextField(
              controller: labelController,
              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.primaryText(context), fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                hintText: 'Etiket (opsiyonel)',
                hintStyle: GoogleFonts.inter(color: AppTheme.secondaryText(context), fontSize: 13),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Pruzsuz koseli, hafif gradyanli ve yumusak/genis golgeli premium
/// "Call to Action" paylas butonu.
class _GradientSubmitButton extends StatelessWidget {
  const _GradientSubmitButton({required this.onPressed, required this.isLoading});

  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;

    return Container(
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: enabled
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.primaryBrand, Color(0xFF8B5CF6)],
              )
            : null,
        color: enabled ? null : AppTheme.pillBackground(context),
        boxShadow: enabled
            ? [BoxShadow(color: AppTheme.primaryBrand.withValues(alpha: 0.32), blurRadius: 25, spreadRadius: 0, offset: const Offset(0, 10))]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(32),
        child: InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: onPressed,
          child: Center(
            child: isLoading
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(
                    'Paylaş',
                    style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
                  ),
          ),
        ),
      ),
    );
  }
}
