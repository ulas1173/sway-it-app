import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/categories/category_providers.dart';
import '../../core/polls/poll_providers.dart';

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
    final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file != null) setState(() => onPicked(file));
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

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _errorMessage = 'Anket oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Anket Oluştur')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Anket Tipi', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ab', label: Text('A / B Karşılaştırma')),
                ButtonSegment(value: 'single', label: Text('Tekli (Evet/Hayır)')),
              ],
              selected: {_pollType},
              onSelectionChanged: (selection) => setState(() {
                _pollType = selection.first;
                _imageA = null;
                _imageB = null;
                _imageSingle = null;
              }),
            ),
            const SizedBox(height: 24),
            categoriesAsync.when(
              data: (categories) => DropdownButtonFormField<String>(
                initialValue: _selectedCategoryId,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: categories
                    .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                    .toList(),
                onChanged: (value) => setState(() => _selectedCategoryId = value),
                validator: (v) => v == null ? 'Kategori seçmelisin' : null,
              ),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Kategoriler yüklenemedi: $e'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _questionController,
              decoration: const InputDecoration(
                labelText: 'Soru',
                hintText: 'Örn: Mezuniyet balosu için hangisi?',
              ),
              maxLength: 200,
              maxLines: 2,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Soru gerekli' : null,
            ),
            const SizedBox(height: 16),
            if (_pollType == 'ab') _buildAbImagePickers() else _buildSingleImagePicker(),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Anonim paylaş'),
              subtitle: const Text('Adın diğer kullanıcılara gösterilmez'),
              value: _isAnonymous,
              onChanged: (v) => setState(() => _isAnonymous = v),
            ),
            const SizedBox(height: 16),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
              ),
            FilledButton(
              onPressed: _isSubmitting ? null : _handleSubmit,
              child: _isSubmitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Paylaş'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAbImagePickers() {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: _ImagePickerTile(
            label: 'A Seçeneği',
            image: _imageA,
            onTap: () => _pickImage((f) => _imageA = f),
            labelController: _labelAController,
            accentColor: scheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ImagePickerTile(
            label: 'B Seçeneği',
            image: _imageB,
            onTap: () => _pickImage((f) => _imageB = f),
            labelController: _labelBController,
            accentColor: scheme.secondary,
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

/// Görsel seçme kutusu: seçilmemişse ikon+etiket, seçilmişse küçük önizleme gösterir.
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
    final borderColor = accentColor ?? scheme.outline;

    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            height: 150,
            decoration: BoxDecoration(
              border: Border.all(color: borderColor, width: image == null ? 1.5 : 2.5),
              borderRadius: BorderRadius.circular(18),
              boxShadow: image != null
                  ? [
                      BoxShadow(
                        color: borderColor.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: image == null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined, size: 32, color: borderColor),
                        const SizedBox(height: 4),
                        Text(label, textAlign: TextAlign.center, style: TextStyle(color: borderColor)),
                      ],
                    ),
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: kIsWeb
                        ? Image.network(image!.path, fit: BoxFit.cover, width: double.infinity)
                        : Image.file(File(image!.path), fit: BoxFit.cover, width: double.infinity),
                  ),
          ),
        ),
        if (labelController != null) ...[
          const SizedBox(height: 8),
          TextField(
            controller: labelController,
            decoration: const InputDecoration(
              labelText: 'Etiket (opsiyonel)',
              isDense: true,
            ),
          ),
        ],
      ],
    );
  }
}
