import 'package:flutter/material.dart';

const forest = Color(0xFF064E3B);
const deepForest = Color(0xFF14532D);
const leaf = Color(0xFF16A34A);
const fresh = Color(0xFF22C55E);
const lime = Color(0xFFA3E635);
const mint = Color(0xFFDCFCE7);
const canvas = Color(0xFFF4F9F5);
const sage = Color(0xFFEAF3EC);
const darkCanvas = Color(0xFF0B1510);
const darkSurface = Color(0xFF14231A);

const brandGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [forest, deepForest, leaf]);

ThemeData buildAppTheme() => _buildTheme(Brightness.light);
ThemeData buildDarkTheme() => _buildTheme(Brightness.dark);

ThemeData _buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: leaf,
    brightness: brightness,
    primary: dark ? lime : forest,
    secondary: dark ? fresh : leaf,
    surface: dark ? darkSurface : Colors.white,
  );
  final border = dark ? const Color(0xFF31513A) : const Color(0xFFDCEBDD);
  final surface = dark ? darkSurface : Colors.white;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? darkCanvas : canvas,
    appBarTheme: AppBarTheme(backgroundColor: dark ? darkCanvas : canvas, foregroundColor: scheme.onSurface, elevation: 0),
    cardTheme: CardThemeData(color: surface, elevation: 0, margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: border))),
    dialogTheme: DialogThemeData(backgroundColor: surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: scheme.primary, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      backgroundColor: dark ? lime : forest, foregroundColor: dark ? darkCanvas : Colors.white,
      minimumSize: const Size(0, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), side: BorderSide(color: border))),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: surface, indicatorColor: dark ? deepForest : mint),
    dividerColor: border,
    textTheme: TextTheme(
      headlineMedium: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: scheme.onSurface, letterSpacing: -0.8),
      headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: scheme.onSurface),
      titleLarge: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: scheme.onSurface),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: scheme.onSurface),
      bodyMedium: TextStyle(fontSize: 14, color: scheme.onSurface),
    ),
  );
}
