import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_widgets.dart';
import 'auth_ui.dart';
import 'sign_up_page.dart';

/// Giriş sayfası - Tema duyarlı, Glassmorphism kart ve kademeli giriş animasyonları.
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  late final AnimationController _animController;
  late final Animation<double> _splashOverlayOpacity;
  late final Animation<double> _logoSize;
  late final Animation<double> _logoTranslateY;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _splashOverlayOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _animController, curve: const Interval(0.15, 0.45, curve: Curves.easeInOut)),
    );
    _logoSize = Tween<double>(begin: 96.0, end: 80.0).animate(
      CurvedAnimation(parent: _animController, curve: const Interval(0.15, 0.55, curve: Curves.easeInOutCubic)),
    );
    _logoTranslateY = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _animController, curve: const Interval(0.15, 0.55, curve: Curves.easeInOutCubic)),
    );

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (!_formKey.currentState!.validate()) {
      HapticFeedback.mediumImpact();
      return;
    }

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
      HapticFeedback.mediumImpact();
      if (mounted) {
        setState(() => _errorMessage = 'E-posta/kullanıcı adı veya şifre hatalı.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const delayOffset = 700;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.slate900 : Colors.white,
        body: AuthBackground(
          child: Stack(
            children: [
              AnimatedBuilder(
                animation: _splashOverlayOpacity,
                builder: (context, child) {
                  if (_splashOverlayOpacity.value == 0) return const SizedBox.shrink();
                  return Container(
                    color: const Color(0xFF151C2C).withValues(alpha: _splashOverlayOpacity.value),
                  );
                },
              ),
              SafeArea(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          const SizedBox(height: 60),
                          AnimatedBuilder(
                            animation: _animController,
                            builder: (context, child) {
                              final screenHeight = MediaQuery.of(context).size.height;
                              final topPadding = MediaQuery.of(context).padding.top;
                              final targetCenterY = topPadding + 60 + 40; // 60 is SizedBox, 40 is half of 80px logo
                              final dy = (screenHeight / 2) - targetCenterY;
                              
                              return Transform.translate(
                                offset: Offset(0, dy * _logoTranslateY.value),
                                child: SwayLogo(size: _logoSize.value),
                              );
                            },
                          ),
                          const SizedBox(height: 20),
                          StaggeredEntrance(
                            controller: _animController,
                            delay: Duration(milliseconds: delayOffset),
                            child: Column(
                              children: [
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
                                // ---- Glassmorphism Form Kartı ----
                                StaggeredEntrance(
                                  controller: _animController,
                                  delay: Duration(milliseconds: 200 + delayOffset),
                                  child: AuthGlassCard(
                                    child: Form(
                                      key: _formKey,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          TextFormField(
                                            controller: _identifierController,
                                            style: TextStyle(color: AppTheme.primaryText(context), fontSize: 14.5),
                                            textInputAction: TextInputAction.next,
                                            autofillHints: const [AutofillHints.username, AutofillHints.email],
                                            decoration: authFieldDecoration(
                                              context,
                                              'E-posta veya kullanıcı adı',
                                              icon: Icons.alternate_email_rounded,
                                            ),
                                            validator: (v) =>
                                                (v == null || v.trim().isEmpty) ? 'Bu alan gerekli' : null,
                                          ),
                                          const SizedBox(height: 14),
                                          TextFormField(
                                            controller: _passwordController,
                                            style: TextStyle(color: AppTheme.primaryText(context), fontSize: 14.5),
                                            obscureText: _obscurePassword,
                                            textInputAction: TextInputAction.done,
                                            autofillHints: const [AutofillHints.password],
                                            onFieldSubmitted: (_) => _handleSignIn(),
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
                                            validator: (v) =>
                                                (v == null || v.isEmpty) ? 'Şifre gerekli' : null,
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
                                            label: 'Giriş Yap',
                                            isLoading: _isLoading,
                                            onPressed: _handleSignIn,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // ---- Kayit ol linki ----
                                StaggeredEntrance(
                                  controller: _animController,
                                  delay: Duration(milliseconds: 400 + delayOffset),
                                  child: Center(
                                    child: TextButton(
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        Navigator.of(context).push(
                                          PageRouteBuilder(
                                            pageBuilder: (context, animation, secondaryAnimation) => const SignUpPage(),
                                            transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                              final fade = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
                                              return FadeTransition(opacity: fade, child: child);
                                            },
                                            transitionDuration: const Duration(milliseconds: 500),
                                          ),
                                        );
                                      },
                                      child: Text.rich(
                                        TextSpan(
                                          text: 'Hesabın yok mu? ',
                                          style: GoogleFonts.inter(
                                            color: AppTheme.secondaryText(context),
                                            fontSize: 14.5,
                                          ),
                                          children: [
                                            TextSpan(
                                              text: 'Kayıt ol',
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
            ],
          ),
        ),
      ),
    );
  }
}
