import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SwayIt'in görsel kimliği: Aydınlık Mod = canlı/modern (Mercan, Gök Mavisi,
/// Kehribar, Karmin, Zümrüt Yeşili). Koyu Mod = Slate 900 arka plan üzerinde
/// neon vurgular (Neon Fuşya, Neon Camgöbeği, Neon Sarı).
///
/// Tipografi: başlıklarda "Baloo 2" (yuvarlak, samimi, karakterli - genç/
/// sosyal bir karar-verme uygulamasına uygun), gövde metninde "Inter"
/// (temiz, okunaklı). Varsayılan Roboto yerine bu ikili, markanın kendine
/// özgü bir kimlik hissi vermesini sağlıyor.
class AppTheme {
  AppTheme._();

  // Aydınlık mod - prototip (SwayUp) paleti: mercan kırmızısı + canlı mavi,
  // açık mavi-gri zemin üzerinde beyaz kartlar.
  static const coral = Color(0xFFFF5A5F); // Mercan (A / birincil)
  static const skyBlue = Color(0xFF4A80F0); // Canlı mavi (B / ikincil)
  static const amber = Color(0xFFF7B500); // Kehribar (coin/enerji)
  static const carmine = Color(0xFF9F1239); // Karmin (hata)
  static const emerald = Color(0xFF10B981); // Zümrüt Yeşili
  static const mint = Color(0xFF2EC4B6); // Nane (favori/kalp)

  /// Prototipteki açık mavi-gri sayfa zemini.
  static const lightBackground = Color(0xFFEEF2F7);

  // Koyu mod - Slate 900 + neon vurgular
  static const slate900 = Color(0xFF0F172A);
  static const neonFuchsia = Color(0xFFFF3DB0);
  static const neonCyan = Color(0xFF22F2E5);
  static const neonYellow = Color(0xFFF6FF3D);

  // Sway ekranindaki aksiyon butonlari: prototiple ayni tonlar (A = mercan,
  // B = canli mavi, geri-al = soluk gri, favori = nane).
  static const actionUndo = Color(0xFFB0B7C3);
  static const actionCoral = coral;
  static const actionMint = mint;
  static const actionSky = skyBlue;

  static TextTheme _brandedTextTheme(Brightness brightness) {
    final baseColor = brightness == Brightness.dark ? Colors.white : slate900;
    final base = brightness == Brightness.dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;

    return GoogleFonts.interTextTheme(base).copyWith(
      displayLarge: GoogleFonts.baloo2(fontWeight: FontWeight.w800, color: baseColor),
      displayMedium: GoogleFonts.baloo2(fontWeight: FontWeight.w800, color: baseColor),
      headlineLarge: GoogleFonts.baloo2(fontWeight: FontWeight.w700, color: baseColor),
      headlineMedium: GoogleFonts.baloo2(fontWeight: FontWeight.w700, color: baseColor),
      titleLarge: GoogleFonts.baloo2(fontWeight: FontWeight.w600, color: baseColor),
    );
  }

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: coral,
      brightness: Brightness.light,
    ).copyWith(
      secondary: skyBlue,
      tertiary: amber,
      error: carmine,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: lightBackground,
      textTheme: _brandedTextTheme(Brightness.light),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: lightBackground,
        surfaceTintColor: Colors.transparent,
        foregroundColor: slate900,
        titleTextStyle: GoogleFonts.baloo2(
            fontWeight: FontWeight.w700, fontSize: 20, color: slate900),
      ),
      cardTheme: CardThemeData(
        elevation: 3,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shadowColor: coral.withOpacity(0.25),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: coral.withOpacity(0.2),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        selectedColor: coral.withOpacity(0.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  static ThemeData get dark {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: neonFuchsia,
      brightness: Brightness.dark,
    ).copyWith(
      secondary: neonCyan,
      tertiary: neonYellow,
      surface: slate900,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: slate900,
      textTheme: _brandedTextTheme(Brightness.dark),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: slate900,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.baloo2(
            fontWeight: FontWeight.w700, fontSize: 20, color: Colors.white),
      ),
      cardTheme: CardThemeData(
        elevation: 4,
        color: const Color(0xFF1E293B), // slate-800
        surfaceTintColor: Colors.transparent,
        shadowColor: neonFuchsia.withOpacity(0.35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF1E293B),
        indicatorColor: neonFuchsia.withOpacity(0.3),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        selectedColor: neonCyan.withOpacity(0.25),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
