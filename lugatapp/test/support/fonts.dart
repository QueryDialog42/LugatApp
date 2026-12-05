import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the bundled app fonts so tests lay text out with real metrics.
Future<void> loadAppFonts() async {
  const fonts = {
    'Commissioner': 'assets/fonts/commissioner/Commissioner-VariableFont.ttf',
    'CrimsonPro': 'assets/fonts/crimson_pro/CrimsonPro-VariableFont_wght.ttf',
    'NotoNaskhArabic':
        'assets/fonts/noto_naskh_arabic/NotoNaskhArabic-VariableFont_wght.ttf',
    'Amiri': 'assets/fonts/amiri/Amiri-Regular.ttf',
    'ArefRuqaa': 'assets/fonts/aref_ruqaa/ArefRuqaa-Regular.ttf',
    'NotoNastaliqUrdu': 'assets/fonts/noto_nastaliq_urdu/NotoNastaliqUrdu-VariableFont_wght.ttf',
    'LugatSulus': 'assets/fonts/lugat_sulus/LugatSulus-Regular.ttf',
  };
  for (final MapEntry(key: family, value: path) in fonts.entries) {
    final bytes = File(path).readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}
