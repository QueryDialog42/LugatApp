import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Builds the app theme for [brightness] from the design tokens.
ThemeData lugatTheme(Brightness brightness) {
  final c = brightness == Brightness.dark
      ? LugatColors.dark
      : LugatColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.primary,
    onPrimary: c.onPrimary,
    primaryContainer: c.primaryContainer,
    onPrimaryContainer: c.onPrimaryContainer,
    secondary: c.secondary,
    onSecondary: c.onSecondary,
    secondaryContainer: c.secondaryContainer,
    onSecondaryContainer: c.onSecondaryContainer,
    error: c.error,
    onError: c.onError,
    surface: c.surface,
    onSurface: c.onSurface,
    onSurfaceVariant: c.onSurfaceVariant,
    surfaceContainerLow: c.surfaceContainerLow,
    surfaceContainer: c.surfaceContainer,
    surfaceContainerHigh: c.surfaceContainerHigh,
    outline: c.outline,
    outlineVariant: c.outlineVariant,
  );
  final base = ThemeData(colorScheme: scheme, brightness: brightness);
  return base.copyWith(
    scaffoldBackgroundColor: c.background,
    textTheme: _withWeightAxis(
      base.textTheme.apply(
        fontFamily: LugatFonts.body,
        bodyColor: c.onSurface,
        displayColor: c.onSurface,
      ),
    ),
    extensions: [c],
  );
}

TextTheme _withWeightAxis(TextTheme t) {
  TextStyle? w(TextStyle? s) => s?.copyWith(
    fontVariations: [
      FontVariation('wght', (s.fontWeight ?? FontWeight.w400).value.toDouble()),
    ],
  );
  return t.copyWith(
    displayLarge: w(t.displayLarge),
    displayMedium: w(t.displayMedium),
    displaySmall: w(t.displaySmall),
    headlineLarge: w(t.headlineLarge),
    headlineMedium: w(t.headlineMedium),
    headlineSmall: w(t.headlineSmall),
    titleLarge: w(t.titleLarge),
    titleMedium: w(t.titleMedium),
    titleSmall: w(t.titleSmall),
    bodyLarge: w(t.bodyLarge),
    bodyMedium: w(t.bodyMedium),
    bodySmall: w(t.bodySmall),
    labelLarge: w(t.labelLarge),
    labelMedium: w(t.labelMedium),
    labelSmall: w(t.labelSmall),
  );
}
