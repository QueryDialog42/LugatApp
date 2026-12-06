import 'package:material_ui/material_ui.dart';

import '../settings_scope.dart';
import '../theme/tokens.dart';
import 'ottoman_scripts_dialog.dart';

/// [base] in the Ottoman font chosen in the scripts dialog, falling back to
/// [LugatFonts.ottoman].
TextStyle ottomanTextStyle(BuildContext context, TextStyle base) {
  final font = OttomanScriptsDialog.chosenFont(
    SettingsScope.of(context)?.ottomanFont,
  );
  if (font == LugatFonts.ottoman) return LugatType.ottoman(base);
  return TextStyle(
    inherit: false,
    fontFamily: font,
    fontFamilyFallback: const [LugatFonts.ottoman],
    fontSize: base.fontSize,
    color: base.color ?? DefaultTextStyle.of(context).style.color,
    textBaseline: TextBaseline.alphabetic,
  );
}
