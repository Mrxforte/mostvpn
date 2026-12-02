import 'package:flutter/material.dart';
abstract final class Palette {
  static const forest = Color(0xFF102A25), deep = Color(0xFF193A31);
  static const green = Color(0xFF27533D), emerald = Color(0xFF4C9B78);
  static const sage = Color(0xFF9EBFA5), cream = Color(0xFFF5F3E9);
  static const card = Color(0xFFECEADF), gold = Color(0xFFC6AB72);
  static const ink = Color(0xFF14251E), border = Color(0xFFD9DDCF);
}
ThemeData mostTheme() => ThemeData(useMaterial3: true, scaffoldBackgroundColor: Palette.cream, colorScheme: ColorScheme.fromSeed(seedColor: Palette.green, primary: Palette.green, surface: Palette.cream), fontFamily: 'Roboto', inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))), cardTheme: CardThemeData(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))));
