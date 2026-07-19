import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SwayIt'in görsel kimliği: Aydınlık Mod = canlı/modern (Mercan, Gök Mavisi,
/// Kehribar, Karmin, Zümrüt Yeşili). Koyu Mod = Instagram/Twitter'in modern
/// iOS standardına uygun gerçek OLED siyahı + katmanlı derin gri yüzeyler
/// üzerinde neon vurgular (Neon Fuşya, Neon Camgöbeği, Neon Sarı).
///
/// Tipografi: başlıklarda "Baloo 2" (yuvarlak, samimi, karakterli - genç/
/// sosyal bir karar-verme uygulamasına uygun), gövde metninde "Inter"
/// (temiz, okunaklı). Varsayılan Roboto yerine bu ikili, markanın kendine
/// özgü bir kimlik hissi vermesini sağlıyor.
class AppTheme {
  AppTheme._();

  // Aydınlık mod - prototip (SwayUp) paleti: mercan kırmızısı + canlı mavi,
  // açık mavi-gri zemin üzerinde beyaz kartlar.
  // Yeni genç ve dinamik ana tema rengi (Elektrik İndigo)
  static const primaryBrand = Color(0xFF6366F1);

  // Eski ana tema rengi olan Mercan, artık SADECE oylama bölümü
  // (kalp/beğeni ikonları ve swipe kartları) için kullanılıyor.
  static const coral = Color(0xFFFF5A5F);
  static const skyBlue = Color(0xFF4A80F0); // Canlı mavi (B / ikincil)
  static const amber = Color(0xFFF7B500); // Kehribar (coin/enerji)
  static const carmine = Color(0xFF9F1239); // Karmin (hata)
  static const emerald = Color(0xFF10B981); // Zümrüt Yeşili
  static const mint = Color(0xFF2EC4B6); // Nane (favori/kalp)

  /// Modern, ferah ve neredeyse beyaz buz-gri sayfa zemini (saf beyaz degil,
  /// prototipe uygun, luks/ferah bir his icin cok hafif grimsi/buz mavisi
  /// kirik beyaz bir ton). Kartlar/AppBar/Bottom nav BUNDAN ayrismak icin
  /// tam beyaz (Colors.white) kullanir - boylece yuzeyler zeminden net
  /// bir sekilde one cikar.
  static const lightBackground = Color(0xFFF4F6F9);

  /// Aydinlik modda basliklarin/metinlerin rengi: cok koyu gri/lacivert -
  /// maksimum okunabilirlik icin.
  static const lightInk = Color(0xFF1C1C1E);

  // Koyu mod - Slate 900 + neon vurgular
  static const slate900 = Color(0xFF0F172A);
  static const neonFuchsia = Color(0xFFFF3DB0);
  static const neonCyan = Color(0xFF22F2E5);
  static const neonYellow = Color(0xFFF6FF3D);

  // Koyu mod - iOS/Instagram/Twitter tarzi OLED palet. Eski lacivert
  // (slate900) zemin tamamen kaldirilip, gercek OLED siyahi + katmanli
  // "elevated dark grey" yuzeyler ile degistirildi.
  /// Ana sayfa zemini: tam OLED siyahi.
  static const oledBlack = Color(0xFF000000);
  /// Alt navigasyon / app bar gibi zeminden hafifce ayrisan yuzeyler.
  static const darkSurface = Color(0xFF0A0A0A);
  /// Kartlar, hap'lar (chip) ve Container'lar icin iOS'un standart
  /// "elevated dark grey" tonu.
  static const darkCard = Color(0xFF1C1C1E);
  /// Secili/aktif durumdaki hafif daha acik ikinci katman (segmented
  /// control'deki secili hap gibi) - darkCard'dan bir ton acik.
  static const darkCardElevated = Color(0xFF2C2C2E);
  /// Yuzeyleri ayiran cok ince, zarif sinir cizgisi rengi.
  static const darkBorder = Color(0xFF262626);
  /// Koyu modda ikincil (daha soluk) metin rengi - okunabilirlik icin
  /// saf griden biraz daha acik.
  static const darkSecondaryText = Color(0xFFB3B3B3);

  /// Kart/yuzey rengi: Aydinlik modda beyaz, Koyu modda iOS'un standart
  /// derin grisi (darkCard). Container/Card gibi yapilarda sabit
  /// `Colors.white` yerine bunu kullanarak koyu modda "kor edici beyaz"
  /// hatasini onluyoruz.
  static Color surfaceCard(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCard : Colors.white;

  /// Segmented control / kapsul-secici gibi elemanlarin ARKA PLANI
  /// (secili olmayan zemin).
  static Color pillBackground(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCard : const Color(0xFFEDEFF4);

  /// Segmented control icindeki SECILI hap - pillBackground'dan bir ton
  /// daha acik/ayrisan.
  static Color pillSelected(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCardElevated : Colors.white;

  /// Yuzeylerin uzerindeki birincil metin/ikon rengi (tam beyaz / cok koyu gri).
  static Color primaryText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? Colors.white : lightInk;

  /// Yuzeylerin uzerindeki ikincil (daha soluk) metin/ikon rengi.
  static Color secondaryText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkSecondaryText : Colors.grey.shade500;

  /// Kartlar arasi ince ayrac / sinir cizgisi rengi.
  static Color hairline(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkBorder : Colors.grey.shade200;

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
    final baseColor = brightness == Brightness.dark ? Colors.white : lightInk;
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
      seedColor: primaryBrand,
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
      // Prototipteki gibi: kut/saf beyaz DEGIL, cok hafif grimsi/buz mavisi
      // kirik beyaz bir zemin - kartlar/AppBar/bottom nav (tam beyaz) bu
      // zeminden bariz sekilde ayrisir.
      scaffoldBackgroundColor: lightBackground,
      textTheme: _brandedTextTheme(Brightness.light),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        // Ust bar (AppBar), zeminden ayrismasi icin tam beyaz.
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: lightInk,
        titleTextStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w600, fontSize: 19, color: lightInk),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (BuildContext context) => const Icon(Icons.arrow_back_ios_new_rounded),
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
      // Alt navigasyon: zeminden ayrismasi icin tam beyaz zemin + cok
      // hafif/yumusak bir golge (softShadow, ilgili sayfada uygulaniyor).
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: primaryBrand.withValues(alpha: 0.2),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: primaryBrand.withValues(alpha: 0.2),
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
      surface: darkCard,
      surfaceContainerHighest: darkCardElevated,
      onSurface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      // Odak (focus) veya sistem highlight cercevelerini kapatmak icin:
      focusColor: Colors.transparent,
      hoverColor: Colors.transparent,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      // Instagram/Twitter'in modern iOS koyu mod standardi: lacivert
      // (slate900) yerine tam OLED siyahi.
      scaffoldBackgroundColor: oledBlack,
      cardColor: darkCard,
      dividerColor: darkBorder,
      textTheme: _brandedTextTheme(Brightness.dark),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: oledBlack,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w600, fontSize: 19, color: Colors.white),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (BuildContext context) => const Icon(Icons.arrow_back_ios_new_rounded),
      ),
      // KRITIK DUZELTME: koyu modda kartlarda ARTIK kenarlik (border)
      // kullanilmiyor - "kut cizgiler yerine derinlik hissi" icin ayrisim
      // sadece renk katmanlamasi (oledBlack zemin -> darkCard yuzey) ve
      // yumusak golge ile saglaniyor.
      cardTheme: CardThemeData(
        elevation: 0,
        color: darkCard, // iOS standart "elevated dark grey"
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      // Bos-durum ekranlarindaki "Yenile" gibi butonlar zifiri siyah
      // zeminde sirtmasin diye: koyu gri/yari-saydam ("cam efekti") zemin +
      // ana vurgu renginde (neonFuchsia) yazi/ikon.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: darkCardElevated,
          foregroundColor: neonFuchsia,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: neonFuchsia.withValues(alpha: 0.25)),
          ),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: darkBorder),
        ),
      ),
      // Alt navigasyon: acik gri kalma hatasi duzeltildi - tamamen siyah/
      // cok koyu gri zemin + ustte ince zarif bir sinir cizgisi.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: darkSurface,
        indicatorColor: neonFuchsia.withValues(alpha: 0.3),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkCard,
        selectedColor: neonCyan.withValues(alpha: 0.25),
        labelStyle: GoogleFonts.inter(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: darkCardElevated,
        contentTextStyle: TextStyle(color: Colors.white),
      ),
    );
  }
}
