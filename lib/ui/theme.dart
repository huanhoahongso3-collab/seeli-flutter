import 'package:flutter/material.dart';

class SeeliColors {
  final Color bg;
  final Color card;
  final Color surface;
  final Color green;
  final Color greenSoft;
  final Color greenPale;
  final Color ink;
  final Color muted;
  final Color line;
  final Color sun;
  final Color night;
  final Color error;

  const SeeliColors({
    required this.bg,
    required this.card,
    required this.surface,
    required this.green,
    required this.greenSoft,
    required this.greenPale,
    required this.ink,
    required this.muted,
    required this.line,
    required this.sun,
    required this.night,
    required this.error,
  });

  static const light = SeeliColors(
    bg: Color(0xFFF6F5F0),
    card: Color(0xFFECEBE4),
    surface: Color(0xFFFFFFFE),
    green: Color(0xFF5F6B4E),
    greenSoft: Color(0xFFA9B79C),
    greenPale: Color(0xFFC9D3BE),
    ink: Color(0xFF2F302B),
    muted: Color(0xFF8B8C84),
    line: Color(0xFFE2E1DA),
    sun: Color(0xFFF5D38A),
    night: Color(0xFF1F211D),
    error: Color(0xFFB0574A),
  );

  static const dark = SeeliColors(
    bg: Color(0xFF161713),
    card: Color(0xFF2A2C25),
    surface: Color(0xFF1F211C),
    green: Color(0xFF7D8D65),
    greenSoft: Color(0xFF4A5440),
    greenPale: Color(0xFF3B4433),
    ink: Color(0xFFECEAE2),
    muted: Color(0xFF9C9D94),
    line: Color(0xFF33352E),
    sun: Color(0xFFE0C07A),
    night: Color(0xFF1F211D),
    error: Color(0xFFD07A6C),
  );

  static SeeliColors of(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return brightness == Brightness.dark ? dark : light;
  }
}

class SeeliTheme {
  static TextStyle mincho(
    BuildContext context, {
    double size = 16,
    FontWeight weight = FontWeight.w400,
    FontStyle style = FontStyle.normal,
    Color? color,
    double? height,
  }) {
    final c = SeeliColors.of(context);
    return TextStyle(
      fontFamily: 'serif',
      fontSize: size,
      fontWeight: weight,
      fontStyle: style,
      color: color ?? c.ink,
      height: height ?? 1.45,
    );
  }

  static ThemeData buildTheme(
    Brightness brightness, {
    ColorScheme? dynamicScheme,
  }) {
    final c = brightness == Brightness.dark
        ? SeeliColors.dark
        : SeeliColors.light;

    final scheme = dynamicScheme ??
        ColorScheme(
          brightness: brightness,
          primary: c.green,
          onPrimary: Colors.white,
          secondary: c.greenSoft,
          onSecondary: c.ink,
          error: c.error,
          onError: Colors.white,
          surface: c.surface,
          onSurface: c.ink,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      cardColor: c.card,
      dividerColor: c.line,
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: c.ink, fontSize: 16),
        bodyMedium: TextStyle(color: c.ink, fontSize: 14),
        bodySmall: TextStyle(color: c.muted, fontSize: 12),
      ),
    );
  }
}
