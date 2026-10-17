import 'package:flutter/material.dart';

class AppTheme {
  // Brand colors from UI/UX Pro Max Design System
  static const Color primary = Color(0xFFDC2626); // Flame Red
  static const Color secondary = Color(0xFFEA580C); // Warm Terracotta
  static const Color accent = Color(0xFFD97706); // Warm Amber Gold
  static const Color background = Color(0xFFFFF8F5); // Warm Gourmet Linen
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF2E1010); // Deep Bordeaux / Chocolate
  static const Color textMuted = Color(0xFF6B7280); // Slate Muted
  static const Color border = Color(0xFFF2E6DF); // Warm Biscuit Border

  // Dark Mode Tokens
  static const Color darkBackground = Color(0xFF140E0E);
  static const Color darkSurface = Color(0xFF221717);
  static const Color darkTextPrimary = Color(0xFFFEE2E2);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.light,
        primary: primary,
        secondary: secondary,
        surface: surface,
        onSurface: textPrimary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
        primary: primary,
        secondary: secondary,
        surface: darkSurface,
        onSurface: darkTextPrimary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkSurface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkSurface,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: darkTextPrimary),
        titleTextStyle: TextStyle(
          color: darkTextPrimary,
          fontSize: 22,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
