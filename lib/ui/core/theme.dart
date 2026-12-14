import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../domain/models/store_config.dart';

/// Builds the app theme from the colours and fonts set in the website admin
/// (Appearance settings), so the app always matches the website.
abstract final class AppTheme {
  /// Set to false in tests so no fonts are downloaded.
  static bool useGoogleFonts = true;

  static const radiusCard = 16.0;
  static const radiusButton = 12.0;

  static ThemeData build(BrandTheme brand) {
    Color c(String slot, Color fallback) => _parse(brand.colors[slot]) ?? fallback;

    final primary = c('primary', Colors.black);
    final scheme = ColorScheme(
      brightness: Brightness.light,
      primary: primary,
      onPrimary: c('on-primary', Colors.white),
      primaryContainer: c('primary-fixed', const Color(0xFFE5E1E4)),
      onPrimaryContainer: c('on-primary-fixed', const Color(0xFF1B1B1D)),
      secondary: c('secondary', const Color(0xFF545F73)),
      onSecondary: c('on-secondary', Colors.white),
      secondaryContainer: c('secondary-container', const Color(0xFFD5E0F8)),
      onSecondaryContainer: c('on-secondary-container', const Color(0xFF586377)),
      tertiary: c('tertiary', primary),
      onTertiary: c('on-tertiary', Colors.white),
      tertiaryContainer: c('tertiary-fixed', const Color(0xFFD1E9D1)),
      onTertiaryContainer: c('on-tertiary-fixed', const Color(0xFF0C2011)),
      error: c('error', const Color(0xFFBA1A1A)),
      onError: c('on-error', Colors.white),
      surface: c('surface', const Color(0xFFFAF9F6)),
      onSurface: c('on-surface', const Color(0xFF1A1C1A)),
      onSurfaceVariant: c('on-surface-variant', const Color(0xFF47464A)),
      surfaceContainerLowest: c('surface-container-lowest', Colors.white),
      surfaceContainerLow: c('surface-container-low', const Color(0xFFF4F3F1)),
      surfaceContainer: c('surface-container', const Color(0xFFEFEEEB)),
      surfaceContainerHigh: c('surface-container-high', const Color(0xFFE9E8E5)),
      surfaceContainerHighest: c('surface-container-highest', const Color(0xFFE3E2E0)),
      outline: c('outline', const Color(0xFF77767B)),
      outlineVariant: c('outline-variant', const Color(0xFFC8C6CA)),
      inverseSurface: c('inverse-surface', const Color(0xFF2F312F)),
      onInverseSurface: c('inverse-on-surface', const Color(0xFFF2F1EE)),
      inversePrimary: c('primary-fixed-dim', const Color(0xFFC8C6C8)),
      shadow: Colors.black,
      scrim: Colors.black,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final textTheme = _textTheme(base.textTheme, brand).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusButton));
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerLowest,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: buttonShape, padding: buttonPadding, textStyle: textTheme.labelLarge),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          textStyle: textTheme.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: scheme.surfaceContainerLowest,
        selectedColor: scheme.primary,
        secondarySelectedColor: scheme.primary,
        checkmarkColor: scheme.onPrimary,
        labelStyle: textTheme.labelLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(radiusButton), borderSide: BorderSide.none),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        indicatorColor: scheme.surfaceContainerHighest,
        surfaceTintColor: Colors.transparent,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelSmall),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        indicatorColor: scheme.surfaceContainerHighest,
        labelType: NavigationRailLabelType.all,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: .6), space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusButton)),
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base, BrandTheme brand) {
    if (!useGoogleFonts) return base;
    TextTheme withFont(TextTheme t, String? family) {
      if (family == null) return t;
      try {
        return GoogleFonts.getTextTheme(family, t);
      } on Exception {
        return t; // Font not in the Google Fonts catalogue: keep the system font.
      }
    }

    final body = withFont(base, brand.bodyFont);
    final heading = withFont(base, brand.headingFont ?? brand.bodyFont);
    final weight = FontWeight.values[((brand.headingWeight ~/ 100) - 1).clamp(0, 8)];
    TextStyle? h(TextStyle? s) => s?.copyWith(fontWeight: weight);

    return body.copyWith(
      displayLarge: h(heading.displayLarge),
      displayMedium: h(heading.displayMedium),
      displaySmall: h(heading.displaySmall),
      headlineLarge: h(heading.headlineLarge),
      headlineMedium: h(heading.headlineMedium),
      headlineSmall: h(heading.headlineSmall),
      titleLarge: h(heading.titleLarge),
    );
  }

  static Color? _parse(String? hex) {
    if (hex == null) return null;
    var h = hex.trim().replaceFirst('#', '');
    if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
    if (h.length == 6) h = 'FF$h';
    if (h.length == 8 && hex.trim().startsWith('#') && hex.trim().length == 9) {
      // CSS #RRGGBBAA -> Flutter AARRGGBB
      h = h.substring(6) + h.substring(0, 6);
    }
    final value = int.tryParse(h, radix: 16);
    return value == null ? null : Color(value);
  }
}
