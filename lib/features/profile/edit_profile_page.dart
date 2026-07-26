import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/profile/profile_providers.dart';
import '../../core/profile/profile_repository.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';

/// Profili Duzenle sayfasi: kullanici adini degistirme ve profil fotografini
/// guncelleme. Degisiklikler sonrasi `profileProvider` invalidate edilir,
/// boylece bu sayfa, Profil sayfasi ve ust bardaki profil ikonu ayni anda
/// guncel veriyi gosterir.
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  late final String _userId = supabase.auth.currentUser!.id;
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _picker = ImagePicker();

  bool _prefilled = false;
  bool _isSavingUsername = false;
  bool _isUploadingAvatar = false;
  String? _usernameError;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _handlePickAvatar() async {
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

    final file = await _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1920,
      maxHeight: 1920,
    );
    if (file == null || !mounted) return;

    CroppedFile? croppedFile;
    try {
      croppedFile = await ImageCropper().cropImage(
        sourcePath: file.path,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Fotoğrafı Kırp',
            toolbarColor: AppTheme.primaryBrand,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
          ),
          IOSUiSettings(
            title: 'Fotoğrafı Kırp',
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
          ),
        ],
      );
    } catch (e) {
      debugPrint('ImageCropper error: $e');
    }

    final targetFilePath = croppedFile?.path ?? file.path;

    setState(() => _isUploadingAvatar = true);
    try {
      await ref.read(profileRepositoryProvider).updateAvatar(_userId, XFile(targetFilePath));
      if (!mounted) return;

      ref.invalidate(profileProvider(_userId));
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profil fotoğrafı güncellendi.')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_friendlyErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _handleSaveUsername() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUsername = ref.read(profileProvider(_userId)).valueOrNull?.username;
    final newUsername = _usernameController.text.trim();

    // Degismemisse gereksiz bir API cagrisi/hata riski yaratmamak icin
    // kisa devre yapiyoruz (is_username_taken RPC kullanicinin kendi
    // adini da "alinmis" sayar).
    if (currentUsername != null && newUsername.toLowerCase() == currentUsername.toLowerCase()) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Değişiklik yapılmadı.')));
      return;
    }

    setState(() {
      _isSavingUsername = true;
      _usernameError = null;
    });

    try {
      final taken = await ref.read(authRepositoryProvider).isUsernameTaken(newUsername);
      if (!mounted) return;
      if (taken) {
        setState(() => _usernameError = 'Bu kullanıcı adı zaten kullanılıyor.');
        return;
      }

      await ref.read(profileRepositoryProvider).updateUsername(_userId, newUsername);
      if (!mounted) return;

      ref.invalidate(profileProvider(_userId));
      ref.invalidate(usernameProvider(_userId));

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Kullanıcı adı güncellendi.')));
    } catch (e) {
      if (mounted) setState(() => _usernameError = _friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _isSavingUsername = false);
    }
  }

  String _friendlyErrorMessage(Object error) {
    if (error is ProfileUpdateException) return error.message;
    return 'İşlem başarısız oldu, lütfen tekrar dene.';
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider(_userId));

    // Kalıcı Çözüm: Context bağımlılıklarını build metodunun en başında çözümlüyoruz.
    final primaryTextColor = AppTheme.primaryText(context);
    final secondaryTextColor = AppTheme.secondaryText(context);

    // Kullanici adi alanini, veri geldiginde SADECE bir kez dolduruyoruz
    // (aksi halde kullanicinin yazarken alan sifirlanir).
    profileAsync.whenData((profile) {
      if (!_prefilled) {
        _usernameController.text = profile.username;
        _prefilled = true;
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Profili Düzenle')),
      body: profileAsync.when(
        data: (_) => _buildBody(primaryTextColor, secondaryTextColor),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Profil yüklenemedi: $e')),
      ),
    );
  }

  Widget _buildBody(Color primaryText, Color secondaryText) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            _buildAvatarSection(secondaryText),
            const SizedBox(height: 32),
            Align(
              alignment: Alignment.centerLeft,
              child: _SectionLabel('Kullanıcı Adı'),
            ),
            const SizedBox(height: 10),
            _BubbleField(
              child: TextFormField(
                controller: _usernameController,
                style: GoogleFonts.inter(fontSize: 14, color: primaryText, fontWeight: FontWeight.w500),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  prefixText: '@',
                  hintText: 'kullanici_adi',
                  hintStyle: GoogleFonts.inter(color: secondaryText, fontSize: 14),
                ),
                maxLength: 24,
                onChanged: (_) {
                  if (_usernameError != null) setState(() => _usernameError = null);
                },
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (value.length < 3 || value.length > 24) {
                    return 'Kullanıcı adı 3-24 karakter olmalı';
                  }
                  if (!usernameRegExp.hasMatch(value)) {
                    return 'Sadece harf, rakam, nokta (.) ve alt çizgi (_) kullanılabilir';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Sadece harf, rakam, nokta (.) ve alt çizgi (_) içerebilir.',
                style: GoogleFonts.inter(fontSize: 12, color: secondaryText),
              ),
            ),
            if (_usernameError != null)
              Padding(
                padding: const EdgeInsets.only(top: 10, left: 4),
                child: Text(
                  _usernameError!,
                  style: GoogleFonts.inter(color: AppTheme.carmine, fontWeight: FontWeight.w500, fontSize: 13),
                ),
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primaryBrand,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  side: BorderSide.none,
                ),
                onPressed: _isSavingUsername ? null : _handleSaveUsername,
                child: _isSavingUsername
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : Text(
                        'Kaydet',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarSection(Color secondaryText) {
    return Column(
      children: [
        Stack(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.surfaceCard(context),
                boxShadow: AppTheme.softShadow,
              ),
              child: UserAvatar(userId: _userId, radius: 48),
            ),
            if (_isUploadingAvatar)
              Positioned.fill(
                child: Container(
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black38),
                  child: const Center(
                    child: SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          icon: const Icon(Icons.photo_camera_outlined, size: 18),
          label: const Text('Profil Fotoğrafını Güncelle'),
          onPressed: _isUploadingAvatar ? null : _handlePickAvatar,
        ),
        const SizedBox(height: 4),
        Text(
          'JPG, PNG veya WEBP - en fazla 5 MB',
          style: GoogleFonts.inter(fontSize: 12, color: secondaryText),
        ),
      ],
    );
  }
}

/// Form bolumleri icin kucuk harflik agirlikli baslik etiketi
/// (poll_create_page.dart'taki ile ayni gorsel dil).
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
/// yuvarlak koseli, yumusak golgeli "hap" alan - form elemanlari icin
/// proje genelindeki ortak gorunum.
class _BubbleField extends StatelessWidget {
  const _BubbleField({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.softShadowSmall,
      ),
      child: child,
    );
  }
}
