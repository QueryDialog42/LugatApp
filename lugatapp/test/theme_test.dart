import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';
import 'package:lugatapp/ui/theme/tokens.dart';

void main() {
  test('colors match the HTML Tailwind config', () {
    const d = LugatColors.dark;
    const l = LugatColors.light;
    expect(d.surface, const Color(0xFF2B2C2E));
    expect(d.surfaceContainerLow, const Color(0xFF323335));
    expect(d.surfaceContainer, const Color(0xFF37383A));
    expect(d.surfaceContainerHigh, const Color(0xFF404144));
    expect(d.primary, const Color(0xFFC4A68A));
    expect(d.secondary, const Color(0xFFB9A89B));
    expect(d.outlineVariant, const Color(0xFF555658));
    expect(d.onSurface, const Color(0xFFE8E6E5));
    expect(l.surface, const Color(0xFFFCF9F8));
    expect(l.primary, const Color(0xFF4B3621));
    expect(l.outlineVariant, const Color(0xFFD6C3B9));
    expect(d.accent, const Color(0xFF4B3621));
    expect(l.accent, d.accent);
  });

  test(
    'explanation gray is #B5B3B2 in dark and on-surface-variant in light',
    () {
      expect(LugatColors.dark.explanation, const Color(0xFFB5B3B2));
      expect(LugatColors.light.explanation, LugatColors.light.onSurfaceVariant);
    },
  );

  test('type tokens keep size, line height, tracking and weight axis', () {
    void check(
      TextStyle s,
      String family,
      double size,
      double line,
      double tracking,
      double weight,
    ) {
      expect(s.fontFamily, family);
      expect(s.fontSize, size);
      expect(s.height! * size, closeTo(line, 1e-9));
      expect(s.letterSpacing, tracking);
      expect(s.fontWeight!.value, weight);
      expect(s.fontVariations, [FontVariation('wght', weight)]);
    }

    check(LugatType.displayLg, 'CrimsonPro', 40, 48, -0.5, 600);
    check(LugatType.ottomanWord, 'NotoNaskhArabic', 32, 44, 0, 700);
    check(LugatType.titleMd, 'Commissioner', 16, 24, 0, 500);
    check(LugatType.bodyLg, 'Commissioner', 16, 26, 0, 400);
    check(LugatType.bodyMd, 'Commissioner', 14, 22, 0, 400);
    check(LugatType.labelSm, 'Commissioner', 12, 16, 0.2, 500);
    expect(
      LugatType.ottoman(LugatType.displayLg).fontFamily,
      'NotoNaskhArabic',
    );
  });

  test('both themes carry the token colors and a weighted body font', () {
    for (final b in Brightness.values) {
      final t = lugatTheme(b);
      final c = t.extension<LugatColors>()!;
      expect(t.brightness, b);
      expect(t.scaffoldBackgroundColor, c.background);
      expect(t.colorScheme.primary, c.primary);
      expect(t.textTheme.bodyMedium!.fontFamily, 'Commissioner');
      expect(t.textTheme.bodyMedium!.fontVariations, isNotEmpty);
    }
  });
}
