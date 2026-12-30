import 'package:material_ui/material_ui.dart';

/// GatiMitra Bento Wellness design system derived from `DESIGN.md`
/// (Stitch project `8952054064936243269`).
///
/// Accessibility targets:
/// - Minimum 18sp body typography (`16sp` only for compact labels/legends)
/// - Minimum 56dp interactive touch targets
/// - High-contrast ink (`#161D1B` / `#4A5652`) on calm off-white & pastel surfaces
abstract final class AppTheme {
  // Core canvas & surfaces
  static const Color background = Color(0xFFF5F6F3); // Soft off-white canvas
  static const Color desktopBackdrop = Color(0xFFE6E8E3); // Calm sage-gray frame
  static const Color surface = Color(0xFFFFFFFF); // Pure white card surface
  static const Color border = Color(0xFFEAECE8); // Subtle hairline border

  // Brand anchors
  static const Color primary = Color(0xFF2A4E46); // Deep forest pine
  static const Color forestPine = Color(0xFF2A4E46);
  static const Color darkCharcoal = Color(0xFF1C2321); // High-contrast CTA anchor
  static const Color primaryContainer = Color(0xFFE2F1E6); // Soft mint tint
  static const Color secondary = Color(0xFFB55A38); // Warm calm terracotta/peach
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Forest pine tonal ramp (used by 10-segment Wellness Index pill bar & charts)
  static const Color primary40 = Color(0xFF41655D);
  static const Color primary50 = Color(0xFF5A7E75);
  static const Color primary70 = Color(0xFF8DB3A9);
  static const Color primary80 = Color(0xFFA8CFC4);
  static const Color primary90 = Color(0xFFC3EBE0);
  static const Color secondary95 = Color(0xFFE5F4EE);

  // Pastel Bento card tints
  static const Color pastelMint = Color(0xFFE2F1E6);
  static const Color pastelPeach = Color(0xFFFCE9E4);
  static const Color pastelLavender = Color(0xFFECE8F8);
  static const Color pastelSky = Color(0xFFE8F1FC);

  // Welcome splash gradient
  static const Color welcomePeach = Color(0xFFF9EFE6);
  static const Color welcomeSage = Color(0xFFE7F1EA);

  // High-contrast ink
  static const Color textPrimary = Color(0xFF161D1B);
  static const Color textSecondary = Color(0xFF4A5652);

  // Status pill colors (high contrast for seniors)
  static const Color statusConnectedBg = Color(0xFFE2F1E6);
  static const Color statusConnectedFg = Color(0xFF1D4A36);
  static const Color statusConnectedBorder = Color(0xFFA8CFC4);

  static const Color statusOfflineBg = Color(0xFFFFF3DC);
  static const Color statusOfflineFg = Color(0xFF7A4500);
  static const Color statusOfflineBorder = Color(0xFFE0B45A);

  static const Color statusAlertBg = Color(0xFFFDECEA);
  static const Color statusAlertFg = Color(0xFF9C1F1A);
  static const Color statusAlertBorder = Color(0xFFD9827C);

  // Radii & spacing tokens
  static const double cardRadius = 24.0;
  static const double iconSquareRadius = 16.0;
  static const double minTapTargetHeight = 56.0;
  static const double maxMobileFrameWidth = 480.0;
  static const double floatingNavClearance = 112.0;

  static const BoxShadow floatingNavShadow = BoxShadow(
    color: Color(0x14161D1B), // rgba(22, 29, 27, 0.08)
    blurRadius: 24,
    offset: Offset(0, 8),
  );

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: textPrimary,
      secondary: secondary,
      onSecondary: Colors.white,
      secondaryContainer: pastelPeach,
      onSecondaryContainer: textPrimary,
      error: Color(0xFFB3261E),
      onError: Colors.white,
      surface: surface,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: border,
    );

    const baseTextTheme = TextTheme(
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.18,
        letterSpacing: -0.5,
        color: textPrimary,
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.4,
        color: textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        height: 1.28,
        letterSpacing: -0.2,
        color: textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.32,
        color: textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.42,
        color: textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: onPrimary,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: baseTextTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: border, width: 1.0),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          minimumSize: const Size(double.infinity, minTapTargetHeight),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          backgroundColor: surface,
          minimumSize: const Size(double.infinity, minTapTargetHeight),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          side: const BorderSide(color: Color(0xFFD5DAD4), width: 1.4),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          minimumSize: const Size(double.infinity, minTapTargetHeight),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: darkCharcoal,
        contentTextStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: darkCharcoal,
        labelStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        shape: const StadiumBorder(),
        side: const BorderSide(color: border, width: 1.0),
      ),
    );
  }
}
