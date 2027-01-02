import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  static const emerald = Color(0xFF0F4C3A);
  static const gold = Color(0xFFB08D3E);
  static const softGold = Color(0xFFD4B26A);

  static ThemeData buildTheme({required int primaryColorHex, required bool isDark}) {
    final paper = isDark ? const Color(0xFF0E1B17) : const Color(0xFFF6EEDB);
    final page = isDark ? const Color(0xFF162822) : const Color(0xFFFCF7EA);
    final ink = isDark ? const Color(0xFFEFE6CF) : const Color(0xFF22312A);
    final accent = isDark ? softGold : emerald;
    final scheme = ColorScheme.fromSeed(
      seedColor: emerald,
      brightness: isDark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: accent,
      secondary: gold,
      surface: page,
      onSurface: ink,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'serif',
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: emerald,
        foregroundColor: Color(0xFFF6EEDB),
        shape: Border(bottom: BorderSide(color: gold, width: 2)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: page,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: gold.withValues(alpha: isDark ? 0.35 : 0.45)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: page,
        indicatorColor: gold.withValues(alpha: 0.28),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: Color(0xFFF6EEDB),
        unselectedLabelColor: Color(0xFFC8D6CF),
        indicatorColor: softGold,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: page,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: gold.withValues(alpha: 0.45)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: gold.withValues(alpha: 0.45)),
        ),
      ),
    );
  }
}
