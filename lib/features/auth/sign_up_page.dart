import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/theme/app_theme.dart';

class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key});

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> {
  static const _passwordRequirementsText =
      'Şifre en az 8 karakter olmalı; büyük harf, küçük harf, '
      'rakam ve özel karakter içermelidir.';
  static const _sequentialDigitsErrorText =
      'Şifre, art arda 3\'ten fazla ardışık rakam (örn. 1234 veya 4321) içeremez.';

  /// Şifre gereksinimlerini kontrol eder, karşılanmıyorsa hata mesajı döner.
  String? _validatePassword(String? value) {
    final v = value ?? '';
    final hasMinLength = v.length >= 8;
    final hasUppercase = RegExp(r'[A-Z]').hasMatch(v);
    final hasLowercase = RegExp(r'[a-z]').hasMatch(v);
    final hasDigit = RegExp(r'[0-9]').hasMatch(v);
    final hasSpecialChar = RegExp(r'[^A-Za-z0-9]').hasMatch(v);

    if (!hasMinLength || !hasUppercase || !hasLowercase || !hasDigit || !hasSpecialChar) {
      return _passwordRequirementsText;
    }
    if (_hasTooManySequentialDigits(v)) {
      return _sequentialDigitsErrorText;
    }
    return null;
  }

  /// Şifrede 3'ten fazla (yani 4 veya daha fazla) art arda gelen, birbirini
  /// artan (1234) ya da azalan (4321) şekilde takip eden rakam olup olmadığını
  /// kontrol eder. Rakamlar string icinde birbirine bitisik olmalidir.
  bool _hasTooManySequentialDigits(String v) {
    var ascendingRun = 1;
    var descendingRun = 1;

    for (var i = 1; i < v.length; i++) {
      final prevChar = v[i - 1];
      final currChar = v[i];
      final bothDigits = RegExp(r'[0-9]').hasMatch(prevChar) && RegExp(r'[0-9]').hasMatch(currChar);

      if (bothDigits) {
        final prevDigit = int.parse(prevChar);
        final currDigit = int.parse(currChar);

        ascendingRun = (currDigit == prevDigit + 1) ? ascendingRun + 1 : 1;
        descendingRun = (currDigit == prevDigit - 1) ? descendingRun + 1 : 1;
      } else {
        ascendingRun = 1;
        descendingRun = 1;
      }

      if (ascendingRun > 3 || descendingRun > 3) return true;
    }
    return false;
  }

  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignUp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim();
    final username = _usernameController.text.trim();

    try {
      final repo = ref.read(authRepositoryProvider);

      // Göndermeden önce çakışmaları kontrol et - kullanıcıya anlık ve net
      // geri bildirim vermek için (ham veritabanı hatası yerine).
      final emailTaken = await repo.isEmailRegistered(email);
      if (emailTaken) {
        setState(() => _errorMessage = 'Bu e-posta adresi zaten kayıtlı.');
        return;
      }

      final usernameTaken = await repo.isUsernameTaken(username);
      if (usernameTaken) {
        setState(() => _errorMessage = 'Bu kullanıcı adı zaten alınmış.');
        return;
      }

      await repo.signUp(email: email, password: _passwordController.text, username: username);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() => _errorMessage = _friendlySignUpError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Ham Supabase/Postgres hatalarını kullanıcıya gösterilecek Türkçe mesaja çevirir.
  /// Ön kontrol (isEmailRegistered/isUsernameTaken) yarış durumunu (iki kullanıcının
  /// aynı anda kayıt olması) yakalayamayabilir; bu yüzden burada da bir güvenlik ağı var.
  String _friendlySignUpError(Object error) {
    final message = error.toString().toLowerCase();

    if (message.contains('already registered') || message.contains('user_already_exists')) {
      return 'Bu e-posta adresi zaten kayıtlı.';
    }
    if (message.contains('profiles_username') || message.contains('username_lower_idx')) {
      return 'Bu kullanıcı adı zaten alınmış.';
    }
    if (message.contains('password')) {
      return _passwordRequirementsText;
    }
    return 'Kayıt başarısız oldu, lütfen tekrar deneyin.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.slate900,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text('Hesap Oluştur', style: GoogleFonts.baloo2(color: Colors.white)),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Stack(
        children: [
          Positioned(top: -70, right: -60, child: _blob(AppTheme.amber, 240)),
          Positioned(bottom: -90, left: -70, child: _blob(AppTheme.coral, 280)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _formKey,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: _usernameController,
                            style: const TextStyle(color: Colors.white),
                            decoration: _fieldDecoration(
                              'Kullanıcı adı',
                              icon: Icons.person_outline,
                              helper: 'Sadece harf, rakam, alt çizgi (_) ve nokta (.)',
                            ),
                            validator: (v) {
                              final value = v?.trim() ?? '';
                              if (value.length < 3 || value.length > 24) {
                                return 'Kullanıcı adı 3-24 karakter olmalı';
                              }
                              if (!RegExp(r'^[a-zA-Z0-9_.]+$').hasMatch(value)) {
                                return 'Sadece harf, rakam, _ ve . kullanılabilir';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _emailController,
                            style: const TextStyle(color: Colors.white),
                            decoration: _fieldDecoration('E-posta', icon: Icons.alternate_email),
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) => (v == null || !v.contains('@'))
                                ? 'Geçerli bir e-posta girin'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            style: const TextStyle(color: Colors.white),
                            decoration: _fieldDecoration(
                              'Şifre',
                              icon: Icons.lock_outline,
                              helper:
                                  '$_passwordRequirementsText\nArt arda 3\'ten fazla ardışık rakam (1234 gibi) içeremez.',
                              helperMaxLines: 3,
                            ),
                            obscureText: true,
                            validator: (v) => _validatePassword(v),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _confirmPasswordController,
                            style: const TextStyle(color: Colors.white),
                            decoration: _fieldDecoration('Şifreyi onayla', icon: Icons.lock_reset),
                            obscureText: true,
                            validator: (v) =>
                                (v != _passwordController.text) ? 'Şifreler uyuşmuyor' : null,
                          ),
                          const SizedBox(height: 24),
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(color: Colors.yellowAccent, fontSize: 13),
                              ),
                            ),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(26),
                                gradient: const LinearGradient(
                                  colors: [AppTheme.coral, AppTheme.skyBlue],
                                ),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(26),
                                  onTap: _isLoading ? null : _handleSignUp,
                                  child: Center(
                                    child: _isLoading
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2, color: Colors.white),
                                          )
                                        : Text(
                                            'Kayıt Ol',
                                            style: GoogleFonts.inter(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blob(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0)]),
      ),
    );
  }

  InputDecoration _fieldDecoration(
    String label, {
    required IconData icon,
    String? helper,
    int? helperMaxLines,
  }) =>
      InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54, fontSize: 13),
        prefixIcon: Icon(icon, color: Colors.white54, size: 20),
        helperText: helper,
        helperMaxLines: helperMaxLines,
        helperStyle: const TextStyle(color: Colors.white38, fontSize: 11),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: AppTheme.coral, width: 1.5),
        ),
      );
}
