import 'package:material_ui/material_ui.dart';

import '../debug_mode.dart';
import '../lazy_fonts.dart';
import '../settings_scope.dart';
import '../theme/tokens.dart';

/// One script sample of [OttomanScriptsDialog].
class ScriptSample {
  /// Turkish name of the script, e.g. `Nesih`.
  final String script;

  /// Font family that draws the sample.
  final String fontFamily;

  /// Font name shown next to the script name.
  final String fontName;

  /// Reference name of the sample in debug mode.
  final String debugName;

  /// Creates a sample.
  const ScriptSample(
    this.script,
    this.fontFamily,
    this.fontName,
    this.debugName,
  );
}

/// Shows [text] in [OttomanScriptsDialog].
///
/// The sample fonts start loading as the dialog opens; each sample is drawn
/// in [LugatFonts.ottoman] until its font arrives.
Future<void> showOttomanScriptsDialog(BuildContext context, String text) {
  LazyFonts.ensureAll().ignore();
  return showDialog<void>(
    context: context,
    builder: (_) => OttomanScriptsDialog(text: text),
  );
}

/// An Ottoman spelling shown large in every [samples] font except the one
/// the entry header uses.
///
/// Long-pressing a sample makes its font the entry header's Ottoman font and
/// closes the dialog. It has no close button: tapping outside it or going
/// back closes it.
class OttomanScriptsDialog extends StatelessWidget {
  /// The Arabic-script spelling to show.
  final String text;

  /// Creates the dialog.
  const OttomanScriptsDialog({super.key, required this.text});

  /// The app's default Ottoman font, shown while another one is chosen.
  static const ScriptSample defaultSample = ScriptSample(
    'Nesih',
    LugatFonts.ottoman,
    'Noto Naskh Arabic',
    'notoNaskh',
  );

  /// Every sample, in display order; the chosen one is left out.
  static const List<ScriptSample> samples = [
    defaultSample,
    ScriptSample('Nesih', LugatFonts.naskhSample, 'Amiri', 'amiri'),
    ScriptSample('Nesih', LugatFonts.dejavuSample, 'DejaVu Sans', 'dejavu'),
    ScriptSample("Rık'a", LugatFonts.ruqaaSample, 'Aref Ruqaa', 'ruqaa'),
    ScriptSample(
      "Ta'lik",
      LugatFonts.nastaliqSample,
      'Noto Nastaliq Urdu',
      'nastaliq',
    ),
    ScriptSample('Sülüs', LugatFonts.thuluthSample, 'Lugat Sülüs', 'thuluth'),
  ];

  /// Notice at the top of the dialog.
  static const String notice = 'Fontu ayarlamak için uzun basın';

  /// Accessible hint of a long-pressable sample.
  static const String chooseHint = 'Bu fontu kullan';

  /// The font family the entry header uses for the saved [setting]:
  /// [defaultSample]'s unless the setting names another sample font.
  static String chosenFont(String? setting) =>
      samples.any((s) => s.fontFamily == setting)
      ? setting!
      : defaultSample.fontFamily;

  /// Font size of the samples.
  static const double sampleSize = 56;

  @override
  Widget build(BuildContext context) {
    final c = LugatColors.of(context);
    final labelStyle = LugatType.labelSm.copyWith(color: c.explanation);
    final settings = SettingsScope.of(context);
    final chosen = chosenFont(settings?.ottomanFont);
    final shown = [
      for (final s in samples)
        if (s.fontFamily != chosen) s,
    ];
    return Dialog(
      backgroundColor: c.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LugatRadii.lg),
      ),
      child: DebugTag(
        name: 'OttomanDialog',
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(LugatSpacing.gutterLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DebugTag(
                name: 'OttomanDialog.notice',
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: c.explanation),
                    const SizedBox(width: LugatSpacing.gutterSm),
                    Expanded(
                      child: Text(
                        notice,
                        style: LugatType.bodyMd.copyWith(color: c.explanation),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LugatSpacing.gutterLg),
              for (final (i, s) in shown.indexed) ...[
                if (i > 0) const SizedBox(height: LugatSpacing.gutterLg),
                DebugTag(
                  name: 'OttomanDialog.${s.debugName}',
                  child: Semantics(
                    onLongPressHint: chooseHint,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPress: settings == null
                          ? null
                          : () {
                              Feedback.forLongPress(context);
                              settings.ottomanFont = s == defaultSample
                                  ? null
                                  : s.fontFamily;
                              Navigator.of(context).pop();
                            },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${s.script} · ${s.fontName}',
                            style: labelStyle,
                          ),
                          const SizedBox(height: LugatSpacing.gutterSm),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              text,
                              maxLines: 1,
                              softWrap: false,
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                inherit: false,
                                fontFamily: s.fontFamily,
                                fontFamilyFallback: const [LugatFonts.ottoman],
                                fontSize: sampleSize,
                                color: c.primary,
                                textBaseline: TextBaseline.alphabetic,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
