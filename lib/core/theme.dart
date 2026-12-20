import 'package:flutter/material.dart';

/// BoaMe's palette and typography, derived from the project UI mockups.
class BoameColors {
  static const red = Color(0xFFE8464A);
  static const redStrong = Color(0xFFD93A3E);
  static const redDeep = Color(0xFFB82C31);
  static const redSoft = Color(0xFFFDECEC);
  static const redFaint = Color(0xFFFFF7F7);
  static const navy = Color(0xFF0F1D33);
  static const ink = Color(0xFF16233A);
  static const inkSoft = Color(0xFF384965);
  static const muted = Color(0xFF6B7A90);
  static const mutedLight = Color(0xFF94A0B3);
  static const line = Color(0xFFE6E9EF);
  static const lineStrong = Color(0xFFD8DDE7);
  static const bg = Color(0xFFF5F6F8);
  static const bgDeep = Color(0xFFEEF0F4);
  static const card = Colors.white;
  static const blue = Color(0xFF2563EB);
  static const blueSoft = Color(0xFFEAF0FF);
  static const green = Color(0xFF16A34A);
  static const greenSoft = Color(0xFFE8F6ED);
  static const greenInk = Color(0xFF15803D);
  static const amber = Color(0xFFD97706);
  static const amberSoft = Color(0xFFFDF1E3);
  static const amberInk = Color(0xFFB45309);
  static const violet = Color(0xFF7C3AED);
  static const violetSoft = Color(0xFFF1EAFE);
}

class BoameTheme {
  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: BoameColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: BoameColors.red,
        primary: BoameColors.red,
        surface: BoameColors.card,
        error: BoameColors.redDeep,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: 'Inter',
        bodyColor: BoameColors.ink,
        displayColor: BoameColors.navy,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: BoameColors.card,
        foregroundColor: BoameColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: BoameColors.ink,
          letterSpacing: -0.2,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: BoameColors.line,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        hintStyle: const TextStyle(
          color: BoameColors.mutedLight,
          fontSize: 14.5,
        ),
        labelStyle: const TextStyle(color: BoameColors.muted, fontSize: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: BoameColors.lineStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: BoameColors.red, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: BoameColors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: BoameColors.red, width: 1.4),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: BoameColors.navy,
        contentTextStyle: const TextStyle(
          fontFamily: 'Inter',
          color: Colors.white,
          fontSize: 13.5,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: BoameColors.navy,
        ),
        contentTextStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          height: 1.5,
          color: BoameColors.muted,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: BoameColors.red,
        selectionColor: BoameColors.redSoft,
        selectionHandleColor: BoameColors.red,
      ),
    );
  }
}

/// Shared text styles.
class BoameText {
  static const display = TextStyle(
    fontFamily: 'Inter',
    fontSize: 30,
    height: 1.12,
    fontWeight: FontWeight.w700,
    color: BoameColors.navy,
    letterSpacing: -0.9,
  );
  static const h1 = TextStyle(
    fontFamily: 'Inter',
    fontSize: 24,
    height: 1.2,
    fontWeight: FontWeight.w700,
    color: BoameColors.navy,
    letterSpacing: -0.5,
  );
  static const h2 = TextStyle(
    fontFamily: 'Inter',
    fontSize: 19,
    height: 1.25,
    fontWeight: FontWeight.w700,
    color: BoameColors.navy,
    letterSpacing: -0.3,
  );
  static const h3 = TextStyle(
    fontFamily: 'Inter',
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: BoameColors.ink,
  );
  static const body = TextStyle(
    fontFamily: 'Inter',
    fontSize: 14.5,
    height: 1.55,
    color: BoameColors.inkSoft,
  );
  static const bodyMuted = TextStyle(
    fontFamily: 'Inter',
    fontSize: 13.5,
    height: 1.55,
    color: BoameColors.muted,
  );
  static const small = TextStyle(
    fontFamily: 'Inter',
    fontSize: 12,
    height: 1.45,
    color: BoameColors.muted,
  );
  static const label = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.7,
    color: BoameColors.inkSoft,
  );
  static const caption = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
    color: BoameColors.muted,
  );
}
