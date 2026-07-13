import 'package:flutter/material.dart';

/// SwayUp'ın görsel kimliği: Aydınlık Mod = canlı/modern (Mercan, Gök Mavisi,
/// Kehribar, Karmin, Zümrüt Yeşili). Koyu Mod = Slate 900 arka plan üzerinde
/// neon vurgular (Neon Fuşya, Neon Camgöbeği, Neon Sarı).
///
/// Bu dosya sadece renk/tema temelini kurar (Faz 5'in ilk adımı). Material 3
/// bileşenleri (Card, Button, AppBar vb.) bu renkleri otomatik kullanacağı
/// icin, tema degisikligi tek basina uygulamanin genelinde gorsel bir sicrama
/// yaratir. Kart/glassmorphism gibi ozel bilesen tasarimlari sonraki adimda.
class AppTheme {
  AppTheme._();

  // Aydınlık mod - canlı palet
  static const coral = Color(0xFFFF6F59); // Mercan
  static const skyBlue = Color(0xFF0EA5E9); // Gök Mavisi
  static const amber = Color(0xFFF59E0B); // Kehribar
  static const carmine = Color(0xFF9F1239); // Karmin
  static const emerald = Color(0xFF10B981); // Zümrüt Yeşili

  // Koyu mod - Slate 900 + neon vurgular
  static const slate900 = Color(0xFF0F172A);
  static const neonFuchsia = Color(0xFFFF3DB0);
  static const neonCyan = Color(0xFF22F2E5);
  static const neonYellow = Color(0xFFF6FF3D);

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
      scaffoldBackgroundColor: const Color(0xFFFAFAFA),
      appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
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
      appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0, backgroundColor: slate900),
    );
  }
}
