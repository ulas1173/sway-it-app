import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/auth/auth_providers.dart';
import 'core/supabase/supabase_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_widgets.dart';
import 'core/theme/theme_mode_provider.dart';
import 'features/auth/sign_in_page.dart';
import 'features/home/home_page.dart';

import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await SupabaseService.initialize();
  } catch (e) {
    debugPrint('SupabaseService.initialize error: $e');
  }

  final prefs = await SharedPreferences.getInstance();

  runApp(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
    child: const SwayItApp(),
  ));
}

class SwayItApp extends ConsumerWidget {
  const SwayItApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SwayIt',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const AuthGate(),
    );
  }
}

/// Auth durumuna göre giriş ekranı ya da ana ekranı gösterir.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      data: (state) {
        final isSignedIn = state.session != null;
        return isSignedIn ? const HomePage() : const SignInPage();
      },
      loading: () {
        final currentSession = SupabaseService.client.auth.currentSession;
        if (currentSession != null) {
          return const HomePage();
        }
        return const _BrandedSplash();
      },
      error: (error, _) {
        return const SignInPage();
      },
    );
  }
}

/// Native splash ile birebir aynı görünüm: oturum kontrolü yapılan kısa
/// anda gösterilir, böylece native splash -> Flutter geçişi fark edilmez.
class _BrandedSplash extends StatelessWidget {
  const _BrandedSplash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF151C2C),
      body: Center(child: SwayLogo(size: 96)),
    );
  }
}
