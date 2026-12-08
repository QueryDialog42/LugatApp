import 'package:material_ui/material_ui.dart';

/// Font family names registered in pubspec.yaml.
abstract final class LugatFonts {
  /// Display and headline text (Tailwind `font-display`, `font-headline`).
  static const String display = 'CrimsonPro';

  /// Ottoman Arabic-script text (Tailwind `font-ottoman`).
  static const String ottoman = 'NotoNaskhArabic';

  /// Title, body and label text (Tailwind `font-title`, `font-body`,
  /// `font-label`).
  static const String body = 'Commissioner';

  /// Naskh (nesih) sample in the Ottoman scripts dialog.
  static const String naskhSample = 'Amiri';

  /// DejaVu Sans sample in the Ottoman scripts dialog: the font the GNOME
  /// extension drew Ottoman text in before it had a font choice.
  static const String dejavuSample = 'DejaVuSans';

  /// Ruq'ah (rık'a) sample in the Ottoman scripts dialog: Aref Ruqaa with ڭ
  /// drawn as a plain ك (`tools/build_fonts.py`).
  static const String ruqaaSample = 'ArefRuqaa';

  /// Nastaliq (ta'lik) sample in the Ottoman scripts dialog: Noto Nastaliq
  /// Urdu with ڭ drawn as its kef with three dots on top, without the inner
  /// stroke (`tools/build_fonts.py`).
  static const String nastaliqSample = 'NotoNastaliqUrdu';

  /// Thuluth (sülüs) sample in the Ottoman scripts dialog: Layla Thuluth,
  /// renamed with its ی joining forms added and ڭ added as its kef with three
  /// dots (`tools/build_fonts.py`).
  static const String thuluthSample = 'LugatSulus';
}

/// Spacing scale (Tailwind `spacing`).
abstract final class LugatSpacing {
  /// `gutter-xs`.
  static const double gutterXs = 4;

  /// `gutter-sm`.
  static const double gutterSm = 8;

  /// `gutter-md`.
  static const double gutterMd = 16;

  /// `gutter-lg`.
  static const double gutterLg = 24;

  /// `gutter-xl`.
  static const double gutterXl = 32;

  /// `section`.
  static const double section = 48;

  /// `page-margin`.
  static const double pageMargin = 24;

  /// Tailwind `max-w-md`, the page's maximum content width.
  static const double maxContentWidth = 448;
}

/// Corner radii (Tailwind `borderRadius`).
abstract final class LugatRadii {
  /// `rounded-sm`.
  static const double sm = 6;

  /// `rounded` and `rounded-md`.
  static const double md = 12;

  /// `rounded-lg`.
  static const double lg = 16;

  /// `rounded-xl`.
  static const double xl = 24;

  /// `rounded-full`.
  static const double full = 9999;
}

/// Transition durations and curves (Tailwind `transition*`).
abstract final class LugatMotion {
  /// `duration-state-change`.
  static const Duration stateChange = Duration(milliseconds: 120);

  /// `ease-state-change`.
  static const Curve stateChangeCurve = Curves.easeOut;

  /// `duration-surface-enter`.
  static const Duration surfaceEnter = Duration(milliseconds: 220);

  /// `ease-surface-enter`.
  static const Curve surfaceEnterCurve = Cubic(0.2, 0, 0, 1);
}

/// Type scale (Tailwind `fontSize`), with the family of each token's usual
/// font class. The weight is also set on the `wght` axis because all three
/// bundled fonts are variable fonts.
abstract final class LugatType {
  static TextStyle _style(
    String family,
    double size,
    double lineHeight,
    double letterSpacing,
    int weight,
  ) => TextStyle(
    fontFamily: family,
    fontSize: size,
    height: lineHeight / size,
    letterSpacing: letterSpacing,
    fontWeight: FontWeight.values[weight ~/ 100 - 1],
    fontVariations: [FontVariation('wght', weight.toDouble())],
  );

  /// `display-lg` in `font-display`.
  static final TextStyle displayLg = _style(
    LugatFonts.display,
    40,
    48,
    -0.5,
    600,
  );

  /// `display-lg-mobile` in `font-display`.
  static final TextStyle displayLgMobile = _style(
    LugatFonts.display,
    32,
    38,
    -0.25,
    600,
  );

  /// `headline-lg` in `font-headline`.
  static final TextStyle headlineLg = _style(
    LugatFonts.display,
    34,
    40,
    -0.25,
    600,
  );

  /// `headline-lg-mobile` in `font-headline`.
  static final TextStyle headlineLgMobile = _style(
    LugatFonts.display,
    28,
    34,
    -0.2,
    600,
  );

  /// `ottoman-word` in `font-ottoman`.
  static final TextStyle ottomanWord = _style(
    LugatFonts.ottoman,
    32,
    44,
    0,
    700,
  );

  /// `title-md` in `font-title`.
  static final TextStyle titleMd = _style(LugatFonts.body, 16, 24, 0, 500);

  /// `body-lg` in `font-body`.
  static final TextStyle bodyLg = _style(LugatFonts.body, 16, 26, 0, 400);

  /// `body-md` in `font-body`.
  static final TextStyle bodyMd = _style(LugatFonts.body, 14, 22, 0, 400);

  /// `label-lg` in `font-label`.
  static final TextStyle labelLg = _style(LugatFonts.body, 14, 20, 0.1, 500);

  /// `label-sm` in `font-label`.
  static final TextStyle labelSm = _style(LugatFonts.body, 12, 16, 0.2, 500);

  /// [base] in `font-ottoman`, as the HTML combines e.g.
  /// `font-ottoman text-display-lg`.
  static TextStyle ottoman(TextStyle base) =>
      base.copyWith(fontFamily: LugatFonts.ottoman);
}

/// Color roles from the Tailwind config, one set per brightness.
///
/// [explanation] is `explanation-gray` (#B5B3B2) in dark mode; light mode
/// uses `light-on-surface-variant` instead (user decision 2026-12-05).
@immutable
class LugatColors extends ThemeExtension<LugatColors> {
  /// `*-primary`.
  final Color primary;

  /// `*-on-primary`.
  final Color onPrimary;

  /// `*-primary-container`.
  final Color primaryContainer;

  /// `*-on-primary-container`.
  final Color onPrimaryContainer;

  /// `*-secondary`.
  final Color secondary;

  /// `*-on-secondary`.
  final Color onSecondary;

  /// `*-secondary-container`.
  final Color secondaryContainer;

  /// `*-on-secondary-container`.
  final Color onSecondaryContainer;

  /// `*-background`.
  final Color background;

  /// `*-on-background`.
  final Color onBackground;

  /// `*-surface`.
  final Color surface;

  /// `*-surface-container-low`.
  final Color surfaceContainerLow;

  /// `*-surface-container`.
  final Color surfaceContainer;

  /// `*-surface-container-high`.
  final Color surfaceContainerHigh;

  /// `*-on-surface`.
  final Color onSurface;

  /// `*-on-surface-variant`.
  final Color onSurfaceVariant;

  /// `*-outline`.
  final Color outline;

  /// `*-outline-variant`.
  final Color outlineVariant;

  /// `*-error`.
  final Color error;

  /// `*-on-error`.
  final Color onError;

  /// `accent`, the same in both modes.
  final Color accent;

  /// `explanation-gray` (dark) or `light-on-surface-variant` (light).
  final Color explanation;

  /// Creates a color set.
  const LugatColors({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.background,
    required this.onBackground,
    required this.surface,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.error,
    required this.onError,
    required this.accent,
    required this.explanation,
  });

  /// The `light-*` tokens.
  static const LugatColors light = LugatColors(
    primary: Color(0xFF4B3621),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF4B3621),
    onPrimaryContainer: Color(0xFFBD9F83),
    secondary: Color(0xFF695C51),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFEFDCCE),
    onSecondaryContainer: Color(0xFF6E6055),
    background: Color(0xFFFCF9F8),
    onBackground: Color(0xFF1B1C1C),
    surface: Color(0xFFFCF9F8),
    surfaceContainerLow: Color(0xFFF6F3F2),
    surfaceContainer: Color(0xFFF0EDED),
    surfaceContainerHigh: Color(0xFFEAE7E7),
    onSurface: Color(0xFF1B1C1C),
    onSurfaceVariant: Color(0xFF5F5E5E),
    outline: Color(0xFF84746C),
    outlineVariant: Color(0xFFD6C3B9),
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    accent: Color(0xFF4B3621),
    explanation: Color(0xFF5F5E5E),
  );

  /// The `dark-*` tokens.
  static const LugatColors dark = LugatColors(
    primary: Color(0xFFC4A68A),
    onPrimary: Color(0xFF402C18),
    primaryContainer: Color(0xFF4B3621),
    onPrimaryContainer: Color(0xFFBD9F83),
    secondary: Color(0xFFB9A89B),
    onSecondary: Color(0xFF392E25),
    secondaryContainer: Color(0xFF53473C),
    onSecondaryContainer: Color(0xFFC6B5A8),
    background: Color(0xFF2B2C2E),
    onBackground: Color(0xFFE8E6E5),
    surface: Color(0xFF2B2C2E),
    surfaceContainerLow: Color(0xFF323335),
    surfaceContainer: Color(0xFF37383A),
    surfaceContainerHigh: Color(0xFF404144),
    onSurface: Color(0xFFE8E6E5),
    onSurfaceVariant: Color(0xFFB5B3B2),
    outline: Color(0xFF8E8D8C),
    outlineVariant: Color(0xFF555658),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    accent: Color(0xFF4B3621),
    explanation: Color(0xFFB5B3B2),
  );

  /// The color set of the current theme.
  static LugatColors of(BuildContext context) =>
      Theme.of(context).extension<LugatColors>()!;

  @override
  LugatColors copyWith() => this;

  @override
  LugatColors lerp(LugatColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return LugatColors(
      primary: c(primary, other.primary),
      onPrimary: c(onPrimary, other.onPrimary),
      primaryContainer: c(primaryContainer, other.primaryContainer),
      onPrimaryContainer: c(onPrimaryContainer, other.onPrimaryContainer),
      secondary: c(secondary, other.secondary),
      onSecondary: c(onSecondary, other.onSecondary),
      secondaryContainer: c(secondaryContainer, other.secondaryContainer),
      onSecondaryContainer: c(onSecondaryContainer, other.onSecondaryContainer),
      background: c(background, other.background),
      onBackground: c(onBackground, other.onBackground),
      surface: c(surface, other.surface),
      surfaceContainerLow: c(surfaceContainerLow, other.surfaceContainerLow),
      surfaceContainer: c(surfaceContainer, other.surfaceContainer),
      surfaceContainerHigh: c(surfaceContainerHigh, other.surfaceContainerHigh),
      onSurface: c(onSurface, other.onSurface),
      onSurfaceVariant: c(onSurfaceVariant, other.onSurfaceVariant),
      outline: c(outline, other.outline),
      outlineVariant: c(outlineVariant, other.outlineVariant),
      error: c(error, other.error),
      onError: c(onError, other.onError),
      accent: c(accent, other.accent),
      explanation: c(explanation, other.explanation),
    );
  }
}
