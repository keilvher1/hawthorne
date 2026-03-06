import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SAO-style HUD 테마 상수
class SaoTheme {
  SaoTheme._();

  // ─── 기본 색상 (라이트 그레이 배경 + 네이비 카드) ───
  static const Color bgDark = Color(0xFFE0E0E0);
  static const Color bgCard = Color(0xFF1A1A2E);
  static const Color bgSurface = Color(0xFF16213E);

  // ─── 네온 액센트 ───
  static const Color cyan = Color(0xFF00BFFF);
  static const Color green = Color(0xFF00FFB4);
  static const Color red = Color(0xFFFF4757);
  static const Color gold = Color(0xFFFFD700);
  static const Color purple = Color(0xFFBB86FC);
  static const Color orange = Color(0xFFFF9F43);

  // ─── 텍스트 ───
  static const Color textPrimary = Color(0xFF2C2C36);
  static const Color textSecondary = Color(0xFF5A5A6A);
  static const Color textMuted = Color(0xFF7A7A8A);

  // ─── 글래스 패널 ───
  static const Color glassBg = Color(0x33E0E0E0);
  static const Color glassBorder = Color(0x4400BFFF);

  // ─── 그라디언트 ───
  static const LinearGradient cyanGradient = LinearGradient(
    colors: [Color(0xFF00BFFF), Color(0xFF0080FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient greenGradient = LinearGradient(
    colors: [Color(0xFF00FFB4), Color(0xFF00CC91)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ─── 글로우 효과 ───
  static List<BoxShadow> cyanGlow({double blur = 12, double spread = 0}) => [
        BoxShadow(
          color: cyan.withValues(alpha: 0.4),
          blurRadius: blur,
          spreadRadius: spread,
        ),
      ];

  static List<BoxShadow> greenGlow({double blur = 12, double spread = 0}) => [
        BoxShadow(
          color: green.withValues(alpha: 0.4),
          blurRadius: blur,
          spreadRadius: spread,
        ),
      ];

  // ─── 텍스트 스타일 ───
  static TextStyle get titleLarge => GoogleFonts.orbitron(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: cyan,
        letterSpacing: 3,
      ).copyWith(fontFamilyFallback: const ['Rajdhani', 'Roboto Mono', 'monospace']);

  static TextStyle get titleMedium => GoogleFonts.orbitron(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: textPrimary,
        letterSpacing: 2,
      ).copyWith(fontFamilyFallback: const ['Rajdhani', 'Roboto Mono', 'monospace']);

  static TextStyle get titleSmall => GoogleFonts.orbitron(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: textPrimary,
        letterSpacing: 1.5,
      ).copyWith(fontFamilyFallback: const ['Rajdhani', 'Roboto Mono', 'monospace']);

  static TextStyle get labelLarge => GoogleFonts.rajdhani(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: textPrimary,
        letterSpacing: 1,
      );

  static TextStyle get labelMedium => GoogleFonts.rajdhani(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: textSecondary,
        letterSpacing: 0.8,
      );

  static TextStyle get labelSmall => GoogleFonts.rajdhani(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: textSecondary,
        letterSpacing: 0.5,
      );

  static TextStyle get bodyLarge => GoogleFonts.rajdhani(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: textPrimary,
      );

  static TextStyle get bodyMedium => GoogleFonts.rajdhani(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: textSecondary,
      );

  static TextStyle get statNumber => GoogleFonts.orbitron(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        color: cyan,
      ).copyWith(fontFamilyFallback: const ['Rajdhani', 'Roboto Mono', 'monospace']);

  // ─── Light 테마 색상 ───
  static const Color bgLight = Color(0xFFF5F5FA);
  static const Color bgCardLight = Color(0xFFFFFFFF);
  static const Color bgSurfaceLight = Color(0xFFE8EAF6);
  static const Color glassBgLight = Color(0x33FFFFFF);
  static const Color glassBorderLight = Color(0x5500BFFF);
  static const Color textPrimaryLight = Color(0xFF1A1A2E);
  static const Color textSecondaryLight = Color(0xFF424242);
  static const Color textMutedLight = Color(0xFF9E9E9E);

  // ─── 테마 헬퍼 (brightness 기반) ───
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bgMain(BuildContext context) =>
      isDark(context) ? bgDark : bgLight;
  static Color bgCardOf(BuildContext context) =>
      isDark(context) ? bgCard : bgCardLight;
  static Color bgSurfaceOf(BuildContext context) =>
      isDark(context) ? bgSurface : bgSurfaceLight;
  static Color glassBgOf(BuildContext context) =>
      isDark(context) ? glassBg : glassBgLight;
  static Color glassBorderOf(BuildContext context) =>
      isDark(context) ? glassBorder : glassBorderLight;
  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? textPrimary : textPrimaryLight;
  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? textSecondary : textSecondaryLight;
  static Color textMutedOf(BuildContext context) =>
      isDark(context) ? textMuted : textMutedLight;

  // ─── 앱 테마 ───
  static ThemeData get darkTheme => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bgDark,
        colorScheme: const ColorScheme.dark(
          primary: cyan,
          secondary: green,
          surface: bgCard,
          error: red,
        ),
        textTheme: TextTheme(
          headlineLarge: titleLarge,
          headlineMedium: titleMedium,
          headlineSmall: titleSmall,
          bodyLarge: bodyLarge,
          bodyMedium: bodyMedium,
          labelLarge: labelLarge,
          labelMedium: labelMedium,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          titleTextStyle: titleMedium,
        ),
        useMaterial3: true,
      );

  static ThemeData get lightTheme => ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: bgLight,
        colorScheme: const ColorScheme.light(
          primary: cyan,
          secondary: green,
          surface: bgCardLight,
          error: red,
        ),
        textTheme: TextTheme(
          headlineLarge: titleLarge.copyWith(color: textPrimaryLight),
          headlineMedium: titleMedium.copyWith(color: textPrimaryLight),
          headlineSmall: titleSmall.copyWith(color: textPrimaryLight),
          bodyLarge: bodyLarge.copyWith(color: textPrimaryLight),
          bodyMedium: bodyMedium.copyWith(color: textSecondaryLight),
          labelLarge: labelLarge.copyWith(color: textPrimaryLight),
          labelMedium: labelMedium.copyWith(color: textSecondaryLight),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          titleTextStyle: titleMedium.copyWith(color: textPrimaryLight),
        ),
        useMaterial3: true,
      );
}
