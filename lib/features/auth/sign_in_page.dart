import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/theme/app_theme.dart';
import 'sign_up_page.dart';

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await ref.read(authRepositoryProvider).signIn(
            identifier: _identifierController.text.trim(),
            password: _passwordController.text,
          );
    } catch (e) {
      // Kasitli olarak genel bir mesaj: kullanici adi bulunamadi mi, sifre mi
      // yanlis - ayrimini disariya sizdirmiyoruz (enumeration onlemi).
      if (mounted) setState(() => _errorMessage = 'E-posta/kullanıcı adı veya şifre hatalı.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.slate900,
      body: Stack(
        children: [
          // Arka planda yumusak renkli "bloom"lar - duz gradient yerine
          // daha az sablon hisi veren, markaya ozgu bir derinlik.
          Positioned(
            top: -80,
            left: -60,
            child: _blob(AppTheme.primaryBrand, 260),
          ),
          Positioned(
            bottom: -100,
            right: -80,
            child: _blob(AppTheme.skyBlue, 320),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildSignatureCards(),
                        const SizedBox(height: 28),
                        Text(
                          'SwayIt',
                          style: GoogleFonts.baloo2(
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: .5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Kaydır, karar ver, Sway et.',
                          style: GoogleFonts.inter(color: Colors.white60, fontSize: 13),
                        ),
                        const SizedBox(height: 32),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _identifierController,
                                style: const TextStyle(color: Colors.white),
                                decoration: _fieldDecoration(
                                  'E-posta veya kullanıcı adı',
                                  icon: Icons.alternate_email,
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty) ? 'Bu alan gerekli' : null,
                              ),
                              const SizedBox(height: 18),
                              TextFormField(
                                controller: _passwordController,
                                style: const TextStyle(color: Colors.white),
                                obscureText: _obscurePassword,
                                decoration: _fieldDecoration(
                                  'Şifre',
                                  icon: Icons.lock_outline,
                                  suffix: IconButton(
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: Colors.white54,
                                      size: 20,
                                    ),
                                    onPressed: () =>
                                        setState(() => _obscurePassword = !_obscurePassword),
                                  ),
                                ),
                                validator: (v) =>
                                    (v == null || v.isEmpty) ? 'Şifre gerekli' : null,
                              ),
                              const SizedBox(height: 26),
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
                                      colors: [AppTheme.primaryBrand, AppTheme.skyBlue],
                                    ),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(26),
                                      onTap: _isLoading ? null : _handleSignIn,
                                      child: Center(
                                        child: _isLoading
                                            ? const SizedBox(
                                                height: 20,
                                                width: 20,
                                                child: CircularProgressIndicator(
                                                    strokeWidth: 2, color: Colors.white),
                                              )
                                            : Text(
                                                'Giriş Yap',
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
                        const SizedBox(height: 20),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const SignUpPage()),
                          ),
                          child: Text(
                            'Hesabın yok mu? Kayıt ol',
                            style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
                          ),
                        ),
                      ],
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

  /// Marka imzasi: hafifce donuk, ust uste binmis 3 "sway karti" - urunun
  /// swipe/karsilastirma konseptini soyut bir sekilde temsil ediyor.
  Widget _buildSignatureCards() {
    return SizedBox(
      height: 92,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -0.24,
            child: _miniCard(AppTheme.skyBlue.withValues(alpha: 0.55), offsetY: 6),
          ),
          Transform.rotate(
            angle: 0.20,
            child: _miniCard(AppTheme.amber.withValues(alpha: 0.55), offsetY: 6),
          ),
          _miniCard(AppTheme.primaryBrand, offsetY: 0, icon: Icons.swipe_rounded),
        ],
      ),
    );
  }

  Widget _miniCard(Color color, {required double offsetY, IconData? icon}) {
    return Transform.translate(
      offset: Offset(0, offsetY),
      child: Container(
        width: 64,
        height: 84,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, 6))],
        ),
        child: icon != null ? Icon(icon, color: Colors.white, size: 28) : null,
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
            colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)]),
      ),
    );
  }

  InputDecoration _fieldDecoration(String label, {required IconData icon, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 13),
      prefixIcon: Icon(icon, color: Colors.white54, size: 20),
      suffixIcon: suffix,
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
        borderSide: BorderSide(color: AppTheme.primaryBrand, width: 1.5),
      ),
    );
  }
}
