import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import 'auth_ui.dart';

/// Kayıt sayfası - Tema duyarlı, Glassmorphism kart ve kademeli giriş animasyonları.
class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key});

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;

  late final AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(() => setState(() {}));
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _confirmPasswordController.dispose();
    _animController.dispose();
    super.dispose();
  }

  /// Sifredeki kuralları değerlendirir
  bool _hasMinLength() => _passwordController.text.length >= 8;
  bool _hasUppercase() => RegExp(r'[A-Z]').hasMatch(_passwordController.text);
  bool _hasLowercase() => RegExp(r'[a-z]').hasMatch(_passwordController.text);
  bool _hasDigit() => RegExp(r'[0-9]').hasMatch(_passwordController.text);
  bool _hasSpecialChar() => RegExp(r'[^A-Za-z0-9]').hasMatch(_passwordController.text);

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

  String? _validatePassword(String? value) {
    if (!_hasMinLength() || !_hasUppercase() || !_hasLowercase() || !_hasDigit() || !_hasSpecialChar()) {
      return 'Lütfen tüm şifre kurallarını karşılayın.';
    }
    if (_hasTooManySequentialDigits(value ?? '')) {
      return 'Art arda en fazla 3 ardışık rakam kullanabilirsiniz (örn. 1234 geçersiz).';
    }
    return null;
  }

  Future<void> _handleSignUp() async {
    if (!_formKey.currentState!.validate()) {
      HapticFeedback.mediumImpact();
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim();
    final username = _usernameController.text.trim();

    try {
      final repo = ref.read(authRepositoryProvider);
      final emailTaken = await repo.isEmailRegistered(email);
      if (!mounted) return;
      if (emailTaken) {
        HapticFeedback.mediumImpact();
        setState(() => _errorMessage = 'Bu e-posta adresi zaten kayıtlı.');
        return;
      }

      final usernameTaken = await repo.isUsernameTaken(username);
      if (!mounted) return;
      if (usernameTaken) {
        HapticFeedback.mediumImpact();
        setState(() => _errorMessage = 'Bu kullanıcı adı zaten alınmış.');
        return;
      }

      await repo.signUp(email: email, password: _passwordController.text, username: username);
      HapticFeedback.lightImpact();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _errorMessage = _friendlySignUpError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _friendlySignUpError(Object error) {
    final message = error.toString().toLowerCase();
    if (message.contains('already registered') || message.contains('user_already_exists')) {
      return 'Bu e-posta adresi zaten kayıtlı.';
    }
    if (message.contains('profiles_username') || message.contains('username_lower_idx')) {
      return 'Bu kullanıcı adı zaten alınmış.';
    }
    return 'Kayıt başarısız oldu, lütfen tekrar deneyin.';
  }

  @override
  Widget build(BuildContext context) {
    final passwordText = _passwordController.text;
    final showRules = passwordText.isNotEmpty;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.slate900 : Colors.white,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            splashRadius: 24,
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.primaryText(context), size: 20),
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).pop();
            },
          ),
        ),
        body: AuthBackground(
          child: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      const SizedBox(height: 60),
                      // ---- Başlık ----
                      StaggeredEntrance(
                        controller: _animController,
                        delay: const Duration(milliseconds: 0),
                        child: Column(
                          children: [
                            const SwayLogo(size: 80),
                            const SizedBox(height: 20),
                            Text(
                              'SwayIt',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.baloo2(
                                fontSize: 38,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primaryText(context),
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Kaydır. Karar ver.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                color: AppTheme.secondaryText(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // ---- Form ----
                            StaggeredEntrance(
                              controller: _animController,
                              delay: const Duration(milliseconds: 150),
                              child: AuthGlassCard(
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      TextFormField(
                                        controller: _usernameController,
                                        style: TextStyle(color: AppTheme.primaryText(context), fontSize: 14.5),
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [AutofillHints.newUsername],
                                        decoration: authFieldDecoration(
                                          context,
                                          'Kullanıcı adı',
                                          icon: Icons.person_outline_rounded,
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
                                      const SizedBox(height: 14),
                                      TextFormField(
                                        controller: _emailController,
                                        style: TextStyle(color: AppTheme.primaryText(context), fontSize: 14.5),
                                        keyboardType: TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [AutofillHints.email],
                                        decoration: authFieldDecoration(
                                          context,
                                          'E-posta',
                                          icon: Icons.alternate_email_rounded,
                                        ),
                                        validator: (v) => (v == null || !v.contains('@'))
                                            ? 'Geçerli bir e-posta girin'
                                            : null,
                                      ),
                                      const SizedBox(height: 14),
                                      TextFormField(
                                        controller: _passwordController,
                                        style: TextStyle(color: AppTheme.primaryText(context), fontSize: 14.5),
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [AutofillHints.newPassword],
                                        decoration: authFieldDecoration(
                                          context,
                                          'Şifre',
                                          icon: Icons.lock_outline_rounded,
                                          suffix: IconButton(
                                            splashRadius: 20,
                                            icon: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_outlined
                                                  : Icons.visibility_off_outlined,
                                              color: AppTheme.secondaryText(context),
                                              size: 20,
                                            ),
                                            onPressed: () =>
                                                setState(() => _obscurePassword = !_obscurePassword),
                                          ),
                                        ),
                                        validator: _validatePassword,
                                      ),
                                      
                                      // Dinamik Şifre Kuralları
                                      AnimatedSize(
                                        duration: const Duration(milliseconds: 250),
                                        curve: Curves.easeOutCubic,
                                        alignment: Alignment.topCenter,
                                        child: showRules
                                            ? Padding(
                                                padding: const EdgeInsets.only(top: 16, left: 4),
                                                child: Column(
                                                  children: [
                                                    PasswordRequirementRow(
                                                        label: 'En az 8 karakter', isMet: _hasMinLength()),
                                                    PasswordRequirementRow(
                                                        label: 'Büyük ve küçük harf',
                                                        isMet: _hasUppercase() && _hasLowercase()),
                                                    PasswordRequirementRow(
                                                        label: 'Rakam ve özel karakter (!@#\$ vs.)',
                                                        isMet: _hasDigit() && _hasSpecialChar()),
                                                    if (_hasTooManySequentialDigits(passwordText))
                                                      const PasswordRequirementRow(
                                                          label: 'Art arda 3\'ten fazla rakam kullanılamaz',
                                                          isMet: false),
                                                  ],
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                      
                                      const SizedBox(height: 14),
                                      TextFormField(
                                        controller: _confirmPasswordController,
                                        style: TextStyle(color: AppTheme.primaryText(context), fontSize: 14.5),
                                        obscureText: _obscureConfirmPassword,
                                        textInputAction: TextInputAction.done,
                                        autofillHints: const [AutofillHints.newPassword],
                                        onFieldSubmitted: (_) => _handleSignUp(),
                                        decoration: authFieldDecoration(
                                          context,
                                          'Şifreyi onayla',
                                          icon: Icons.lock_reset_rounded,
                                          suffix: IconButton(
                                            splashRadius: 20,
                                            icon: Icon(
                                              _obscureConfirmPassword
                                                  ? Icons.visibility_outlined
                                                  : Icons.visibility_off_outlined,
                                              color: AppTheme.secondaryText(context),
                                              size: 20,
                                            ),
                                            onPressed: () => setState(
                                                () => _obscureConfirmPassword = !_obscureConfirmPassword),
                                          ),
                                        ),
                                        validator: (v) =>
                                            (v != _passwordController.text) ? 'Şifreler uyuşmuyor' : null,
                                      ),

                                      // Hata Mesajı
                                      AnimatedSize(
                                        duration: const Duration(milliseconds: 250),
                                        curve: Curves.easeOutCubic,
                                        alignment: Alignment.topCenter,
                                        child: _errorMessage == null
                                            ? const SizedBox.shrink()
                                            : Padding(
                                                padding: const EdgeInsets.only(top: 16),
                                                child: AuthErrorBanner(message: _errorMessage!),
                                              ),
                                      ),

                                      const SizedBox(height: 28),

                                      AuthGradientButton(
                                        label: 'Kayıt Ol',
                                        isLoading: _isLoading,
                                        onPressed: _handleSignUp,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            // ---- Girişe Dön ----
                            StaggeredEntrance(
                              controller: _animController,
                              delay: const Duration(milliseconds: 300),
                              child: Center(
                                child: TextButton(
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    Navigator.of(context).pop();
                                  },
                                  child: Text.rich(
                                    TextSpan(
                                      text: 'Zaten hesabın var mı? ',
                                      style: GoogleFonts.inter(
                                        color: AppTheme.secondaryText(context),
                                        fontSize: 14.5,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: 'Giriş yap',
                                          style: GoogleFonts.inter(
                                            color: AppTheme.skyBlue,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
