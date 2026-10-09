import 'package:flutter/material.dart';

class AppTheme {
  // Brand colors from UI/UX Pro Max Design System
  static const Color primary = Color(0xFFDC2626); // Flame Red
  static const Color secondary = Color(0xFFF87171); // Warm Coral
  static const Color accent = Color(0xFFA16207); // Warm Gold
  static const Color background = Color(0xFFFEF2F2); // Warm Cream
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF450A0A); // Bordeaux Dark
  static const Color textMuted = Color(0xFF475569); // Slate Muted
  static const Color border = Color(0xFFFECACA);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: secondary,
        surface: surface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
