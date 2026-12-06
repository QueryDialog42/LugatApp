import 'dart:io';

import 'package:flutter/services.dart';
import 'package:lugatapp/ui/lazy_fonts.dart';

Future<void>? _loaded;

/// Loads the bundled app fonts, the [LazyFonts] included, once per test file
/// so tests lay text out with real metrics.
///
/// Call it from `setUpAll`: loading a font schedules a frame callback that
/// fails a widget test which does not pump again before it ends.
Future<void> loadAppFonts() => _loaded ??= _load();

Future<void> _load() async {
  const fonts = {
    'Commissioner': 'assets/fonts/commissioner/Commissioner-VariableFont.ttf',
    'CrimsonPro': 'assets/fonts/crimson_pro/CrimsonPro-VariableFont_wght.ttf',
    'NotoNaskhArabic':
        'assets/fonts/noto_naskh_arabic/NotoNaskhArabic-VariableFont_wght.ttf',
  };
  for (final MapEntry(key: family, value: path) in fonts.entries) {
    final bytes = File(path).readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
  await LazyFonts.ensureAll();
}
