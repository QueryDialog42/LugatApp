import 'package:flutter/services.dart';

import 'theme/tokens.dart';

/// The scripts dialog's sample fonts. They are bundled as plain assets, not
/// under `fonts:` in pubspec.yaml, because the web engine downloads every
/// `fonts:` family before the first frame; these load on first use instead.
/// Text laid out before a font arrives is laid out again when it does.
abstract final class LazyFonts {
  /// Asset path of each lazily loaded font family.
  static const Map<String, String> assets = {
    LugatFonts.naskhSample: 'assets/fonts/amiri/Amiri-Regular.ttf',
    LugatFonts.dejavuSample: 'assets/fonts/dejavu_sans/DejaVuSans.ttf',
    LugatFonts.ruqaaSample: 'assets/fonts/aref_ruqaa/ArefRuqaa-Regular.ttf',
    LugatFonts.nastaliqSample:
        'assets/fonts/noto_nastaliq_urdu/NotoNastaliqUrdu-VariableFont_wght.ttf',
    LugatFonts.thuluthSample: 'assets/fonts/lugat_sulus/LugatSulus-Regular.ttf',
  };

  static final Map<String, Future<void>> _loads = {};

  /// Loads [family] once if it is one of [assets]; other families, and null,
  /// complete at once.
  static Future<void> ensure(String? family) {
    final asset = assets[family];
    if (family == null || asset == null) return Future.value();
    return _loads[family] ??= (FontLoader(
      family,
    )..addFont(rootBundle.load(asset))).load();
  }

  /// Loads every family of [assets].
  static Future<void> ensureAll() => Future.wait(assets.keys.map(ensure));
}
