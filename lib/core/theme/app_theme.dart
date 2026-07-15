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

  /// Modern, ferah ve neredeyse beyaz buz-gri sayfa zemini (saf beyaz degil,
  /// premium/temiz bir his icin cok hafif mavimsi bir ton).
  static const lightBackground = Color(0xFFF6F7FB);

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

  /// Premium/modern gorunum icin cok hafif, genis yayilimli ve yumusak
  /// golgeler - koyu/sert siyah golgelerin yerine gecer. Kartlar, rozetler ve
  /// butonlarda tutarli bir "derinlik" hissi icin tek yerden yonetiliyor.
  static const List<BoxShadow> softShadow = [
    BoxShadow(color: Color(0x0F000000), blurRadius: 25, spreadRadius: 0, offset: Offset(0, 8)),
  ];

  /// Rozetler / kucuk elemanlar icin daha hafif bir varyant.
  static const List<BoxShadow> softShadowSmall = [
    BoxShadow(color: Color(0x0F000000), blurRadius: 14, spreadRadius: 0, offset: Offset(0, 4)),
  ];

  static TextTheme _brandedTextTheme(Brightness brightness) {
    final baseColor = brightness == Brightness.dark ? Colors.white : slate900;
    final base = brightness == Brightness.dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;

    // Baloo2'nin yuvarlak/kalin karakteri eski nesil bir his verdigi icin
    // basliklarda da govde metniyle ailesi uyumlu, daha zarif ve guncel bir
    // gorunum saglayan Poppins'e (orta agirliklarla) geciyoruz.
    return GoogleFonts.interTextTheme(base).copyWith(
      displayLarge: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: baseColor),
      displayMedium: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: baseColor),
      headlineLarge: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: baseColor),
      headlineMedium: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: baseColor),
      titleLarge: GoogleFonts.poppins(fontWeight: FontWeight.w500, color: baseColor),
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
        titleTextStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w600, fontSize: 19, color: slate900),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: coral.withValues(alpha: 0.2),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        selectedColor: coral.withValues(alpha: 0.2),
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
        titleTextStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w600, fontSize: 19, color: Colors.white),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: const Color(0xFF1E293B), // slate-800
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF1E293B),
        indicatorColor: neonFuchsia.withValues(alpha: 0.3),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        selectedColor: neonCyan.withValues(alpha: 0.25),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
