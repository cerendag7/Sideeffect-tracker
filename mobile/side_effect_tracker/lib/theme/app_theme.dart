import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';

/// The whole look of the app in one place: colours, font, corners, buttons.
/// Change a value here and every screen follows.
abstract final class AppTheme {
  /// Main colour: header, bottom bar, normal buttons.
  static const Color navy = Color(0xFF111C54);
  static const Color blue = Color(0xFF2B3FA8);

  /// Accent: only for the one main action of a screen.
  static const Color coral = Color(0xFFFF7A5C);
  static const Color onCoral = Color(0xFF3A0F06);

  static const double radius = 26;
  static const double cardElevation = 3;

  /// The one main button of a screen.
  static final ButtonStyle mainButton = FilledButton.styleFrom(
    backgroundColor: coral,
    foregroundColor: onCoral,
  );

  /// Red, only for calling 112.
  static final ButtonStyle emergencyButton = FilledButton.styleFrom(
    backgroundColor: const Color(0xFFC2261D),
    foregroundColor: Colors.white,
  );

  static ThemeData light() => _build(
        ColorScheme.fromSeed(seedColor: blue).copyWith(
          primary: const Color(0xFF22358F),
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFE0E6FC),
          onPrimaryContainer: navy,
          secondaryContainer: const Color(0xFFE6EAFB),
          onSecondaryContainer: navy,
          tertiaryContainer: const Color(0xFFFFEFC6),
          onTertiaryContainer: const Color(0xFF4A3500),
          surface: const Color(0xFFF4F5FB),
          onSurface: const Color(0xFF121A42),
          onSurfaceVariant: const Color(0xFF5A6286),
          surfaceContainerLowest: Colors.white,
          surfaceContainerHighest: const Color(0xFFE6EAFB),
          outline: const Color(0xFF7B83A6),
          outlineVariant: const Color(0xFFE2E6F3),
          error: const Color(0xFFB3261E),
        ),
        card: Colors.white,
      );

  static ThemeData dark() => _build(
        ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark)
            .copyWith(
          primary: const Color(0xFFB4C1FF),
          onPrimary: navy,
          primaryContainer: const Color(0xFF2A387F),
          onPrimaryContainer: const Color(0xFFE0E6FC),
          secondaryContainer: const Color(0xFF242D5C),
          onSecondaryContainer: const Color(0xFFE0E6FC),
          tertiaryContainer: const Color(0xFF4A3A10),
          onTertiaryContainer: const Color(0xFFFFEFC6),
          surface: const Color(0xFF0B0F26),
          onSurface: const Color(0xFFEDEFFA),
          onSurfaceVariant: const Color(0xFFAAB1D3),
          surfaceContainerHighest: const Color(0xFF2A3160),
          outline: const Color(0xFF858DB3),
          outlineVariant: const Color(0xFF272E57),
        ),
        card: const Color(0xFF171D40),
      );

  static ThemeData _build(ColorScheme colors, {required Color card}) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: 'Manrope',
    );
    final text = base.textTheme;
    const pill = StadiumBorder();
    const buttonText = TextStyle(
      fontFamily: 'Manrope',
      fontSize: 15,
      fontWeight: FontWeight.w600,
    );
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      scaffoldBackgroundColor: colors.surface,
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium?.copyWith(
          fontFamily: 'Outfit',
          fontSize: 32,
          height: 1.12,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.6,
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontFamily: 'Outfit',
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        titleLarge: text.titleLarge?.copyWith(
          fontFamily: 'Outfit',
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleMedium: text.titleMedium?.copyWith(
          fontFamily: 'Outfit',
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        bodyMedium: text.bodyMedium?.copyWith(
          fontSize: 15,
          height: 1.45,
          letterSpacing: 0,
        ),
        bodySmall: text.bodySmall?.copyWith(
          fontSize: 13,
          height: 1.4,
          letterSpacing: 0,
          color: colors.onSurfaceVariant,
        ),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 21,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: cardElevation,
        shadowColor: const Color(0x66111C54),
        margin: const EdgeInsets.symmetric(vertical: 6),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: pill,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: pill,
          side: BorderSide(color: colors.outlineVariant),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          textStyle: buttonText,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        side: BorderSide(color: colors.outlineVariant),
        shape: pill,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: border(colors.outlineVariant),
        enabledBorder: border(colors.outlineVariant),
        focusedBorder: border(colors.primary, 2),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        width: 300,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

/// Background and text colour of an alert, readable in the light and the dark theme.
({Color background, Color foreground}) alertColors(
    AlertLevel level, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return switch (level) {
    AlertLevel.urgent => dark
        ? (background: const Color(0xFF4A1916), foreground: const Color(0xFFFFDAD5))
        : (background: const Color(0xFFFBE4E1), foreground: const Color(0xFF8C1D18)),
    AlertLevel.warning => dark
        ? (background: const Color(0xFF43320F), foreground: const Color(0xFFFBE3B0))
        : (background: const Color(0xFFFBF0D9), foreground: const Color(0xFF6E4A06)),
    AlertLevel.info => dark
        ? (background: const Color(0xFF242D5C), foreground: const Color(0xFFE0E6FC))
        : (background: const Color(0xFFE6EAFB), foreground: const Color(0xFF111C54)),
  };
}
