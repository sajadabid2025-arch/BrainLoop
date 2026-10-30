import 'package:flutter/material.dart';

import '../catalog.dart';
import 'brain_style.dart';

class BrainTokens {
  static const double gap = 16, small = 8, large = 24, page = 24;
  static const BorderRadius card = BorderRadius.all(Radius.circular(24));
  static const BorderRadius button = BorderRadius.all(Radius.circular(18));
  static const Duration fast = Duration(milliseconds: 170);
  static const Duration normal = Duration(milliseconds: 240);
}

// Each collectible theme owns a distinct canvas and surface as well as its
// accent. All light canvases stay near white and dark ones stay near black so
// Material's generated onSurface roles remain readable across the catalog.
const _lightSurfaces = <(Color, Color)>[
  (Color(0xFFF8F8FC), Color(0xFFFFFFFF)), // Clean White
  (Color(0xFFF5F3FD), Color(0xFFFEFCFF)), // Midnight
  (Color(0xFFF3F3F5), Color(0xFFFFFFFF)), // AMOLED
  (Color(0xFFEDF7FB), Color(0xFFF9FDFF)), // Ocean
  (Color(0xFFF0F9F5), Color(0xFFFAFFFC)), // Aurora
  (Color(0xFFF4F1FC), Color(0xFFFEFCFF)), // Galaxy
  (Color(0xFFF0F9FB), Color(0xFFFCFEFF)), // Frost
  (Color(0xFFFCF2F6), Color(0xFFFFFBFD)), // Sakura
  (Color(0xFFF0F6EF), Color(0xFFFCFEFA)), // Forest
  (Color(0xFFFFF3ED), Color(0xFFFFFCF9)), // Sunset
  (Color(0xFFFBF5E9), Color(0xFFFFFCF5)), // Desert
  (Color(0xFFEDF7FA), Color(0xFFF8FEFF)), // Cyber
  (Color(0xFFF7F1FB), Color(0xFFFFFBFF)), // Purple Dream
  (Color(0xFFFCF1F8), Color(0xFFFFFBFD)), // Candy
  (Color(0xFFF9F2EF), Color(0xFFFFFCF8)), // Retro
  (Color(0xFFF1F3FA), Color(0xFFFBFCFF)), // Pixel
  (Color(0xFFF8F5ED), Color(0xFFFFFEFA)), // Paper
  (Color(0xFFF0F7F7), Color(0xFFFBFFFF)), // Glass
  (Color(0xFFF4F4F4), Color(0xFFFFFFFF)), // Monochrome
  (Color(0xFFF6F2FB), Color(0xFFFFFCFF)), // Royal
  (Color(0xFFFCF1EF), Color(0xFFFFFCFA)), // Lava
  (Color(0xFFEDF7F9), Color(0xFFFCFFFF)), // Arctic
  (Color(0xFFF1F3FA), Color(0xFFFBFCFF)), // Night Sky
  (Color(0xFFF7F8FA), Color(0xFFFFFFFF)), // Minimal Pro
];

ThemeData brainTheme(String themeId, String appearance, bool highContrast) {
  final index = int.tryParse(themeId.split('_').last) ?? 0;
  final themeIndex = index.clamp(0, themeColors.length - 1).toInt();
  final seed = themeColors[themeIndex];
  // MaterialApp applies ThemeMode.system dynamically. Do not capture the
  // platform brightness once while creating a ThemeData object.
  final dark = appearance == 'dark';
  final scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: dark ? Brightness.dark : Brightness.light,
    contrastLevel: highContrast ? 0.8 : 0.1,
  );
  final (lightBackground, lightSurface) = _lightSurfaces[themeIndex];
  final background = dark
      ? themeIndex == 2
            ? const Color(0xFF050506)
            : Color.lerp(const Color(0xFF10131A), seed, .075)!
      : lightBackground;
  final surface = dark
      ? themeIndex == 2
            ? const Color(0xFF111113)
            : Color.lerp(const Color(0xFF1C2028), seed, .09)!
      : lightSurface;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    fontFamily: null,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.1,
      ),
      headlineMedium: TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.7,
      ),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 16, height: 1.4),
      bodyMedium: TextStyle(fontSize: 14, height: 1.4),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shadowColor: const Color(0x0D6664AA),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BrainTokens.card,
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .20)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(52, 52),
        shape: const RoundedRectangleBorder(borderRadius: BrainTokens.button),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(52, 52),
        shape: const RoundedRectangleBorder(borderRadius: BrainTokens.button),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(borderRadius: BrainTokens.button),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: BrainStyle.violet,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600),
      side: BorderSide.none,
      shape: const StadiumBorder(),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: dark ? const Color(0xFF3C325D) : const Color(0xFFECE6FF),
      elevation: 0,
      height: 76,
    ),
    navigationRailTheme: NavigationRailThemeData(backgroundColor: surface),
  );
}
