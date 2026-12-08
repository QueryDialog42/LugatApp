import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lugat_core/lugat_core.dart' show containsArabicScript;

import '../data/dictionary.dart';
import 'components/app_toast.dart';
import 'components/ottoman_text_style.dart';
import 'components/rotating_prompt.dart';
import 'components/search_bar.dart';
import 'debug_mode.dart';
import 'search_screen.dart';
import 'theme/tokens.dart';

/// The "Çeviri" screen: a sentence typed in Ottoman or Latin letters is
/// written in the other script. It shows spelling only, never meanings.
///
/// The result is drawn in the highlight color of the Ottoman headword
/// (`primary`; the same as `accent` in light mode, readable in dark mode). Words with several spellings
/// are underlined; tapping one lists the others to choose from, each
/// Ottoman spelling with its Latin reading. In Rık'a, which writes kâf-ı
/// nûnî (ڭ) only as a plain kef, no ڭ spelling is offered. Words that were not found keep their source text
/// in the error color. Long-pressing the result copies it.
class TranslateScreen extends StatefulWidget {
  /// The transliterator, or a future of it. The screen shows at once; a
  /// sentence typed before it is ready runs when it arrives.
  final FutureOr<SentenceTranslator> translator;

  /// How long typing must pause before the sentence is transliterated;
  /// zero runs on every change. Submitting always runs at once.
  final Duration liveDelay;

  /// Creates the screen.
  const TranslateScreen({
    super.key,
    required this.translator,
    this.liveDelay = const Duration(milliseconds: 300),
  });

  /// App bar title.
  static const String title = 'Çeviri';

  /// The first prompt, shown when the field becomes empty.
  static const String prompt =
      'Osmanlıca ya da Latin harfli bir cümle yazın\n'
      '(Kitabı buraya bırakmıştım)';

  /// Shown in turn in the middle of the screen while the field is empty,
  /// starting with [prompt] and wrapping around after the last, with the
  /// timing of [SearchScreen.prompts].
  static const List<String> prompts = [
    prompt,
    'Cümleyi olduğu gibi yazın',
    'Osmanlıca veya Latin yazabilirsiniz',
    'Hızlı, ücretsiz, çevrimdışı',
  ];

  /// Placeholder of the input.
  static const String placeholder = 'Cümle yazın';

  /// Accessible label of the input's button.
  static const String buttonLabel = 'Çevir';

  /// Most characters the input accepts.
  static const int maxLength = 500;

  /// Most lines the input grows to.
  static const int maxLines = 4;

  /// Explains the underline under words with other spellings.
  static const String ambiguousNote =
      'Altı çizili kelimelerin başka yazımları da var; seçmek için dokunun.';

  /// Explains the color of words that were not found.
  static const String notFoundNote =
      'Kırmızı kelimeler sözlükte bulunamadı; yazıldıkları gibi bırakıldı.';

  /// Title of the sheet listing a word's spellings.
  static const String optionsTitle = 'Yazımlar';

  /// Accessible hint of the long-pressable result.
  static const String copyHint = 'Çeviriyi kopyala';

  /// Toast shown after the result is copied.
  static const String copiedMessage = 'Çeviri kopyalandı';

  /// Shown in place of the page when the dictionary fails to open.
  static const String openError = 'Sözlük açılamadı';

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen> {
  final _controller = TextEditingController();
  Timer? _live;
  SentenceTranslator? _translator;
  String? _pending;
  Object? _openError;
  bool _fieldEmpty = true;
  SentenceView? _result;
  final Map<int, int> _chosen = {};
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    final translator = widget.translator;
    if (translator is SentenceTranslator) {
      _translator = translator;
      return;
    }
    translator.then(
      (t) {
        if (!mounted) return;
        _translator = t;
        final pending = _pending;
        _pending = null;
        if (pending != null) _run(pending);
      },
      onError: (Object e) {
        if (mounted) setState(() => _openError = e);
      },
    );
  }

  @override
  void dispose() {
    _live?.cancel();
    _controller.dispose();
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  void _run(String text) {
    _live?.cancel();
    final sentence = text.trim();
    if (sentence.isEmpty) return;
    final translator = _translator;
    if (translator == null) {
      _pending = sentence;
      return;
    }
    setState(() {
      _result = translator.transliterate(sentence);
      _chosen.clear();
    });
  }

  void _onChanged(String text) {
    _live?.cancel();
    _pending = null;
    if (text.trim().isEmpty) {
      setState(() {
        _fieldEmpty = true;
        _result = null;
        _chosen.clear();
      });
      return;
    }
    if (_fieldEmpty) setState(() => _fieldEmpty = false);
    if (widget.liveDelay == Duration.zero) return _run(text);
    _live = Timer(widget.liveDelay, () => _run(text));
  }

  String _text(int i, WordView w) =>
      w.found ? w.options[_chosen[i] ?? 0] : w.source;

  /// The result as shown: without kâf-ı nûnî spellings in Rık'a.
  SentenceView? get _shown {
    final result = _result;
    if (result == null || !result.toOttoman) return result;
    return chosenFontHidesKafINuni(context) ? result.withoutKafINuni() : result;
  }

  String get _resultText {
    final result = _shown;
    if (result == null) return '';
    return [for (final (i, w) in result.words.indexed) _text(i, w)].join();
  }

  Future<void> _choose(int i, WordView w, TextStyle style, bool rtl) async {
    final c = LugatColors.of(context);
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: c.surfaceContainer,
      builder: (context) => SafeArea(
        child: DebugTag(
          name: 'TranslateOptions',
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  LugatSpacing.pageMargin,
                  LugatSpacing.gutterMd,
                  LugatSpacing.pageMargin,
                  LugatSpacing.gutterSm,
                ),
                child: Text(
                  TranslateScreen.optionsTitle,
                  style: LugatType.labelLg.copyWith(color: c.explanation),
                ),
              ),
              for (final (j, o) in w.options.indexed)
                ListTile(
                  title: Text(
                    o,
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    style: style,
                  ),
                  subtitle: switch (w.readingOf(j)) {
                    final reading? => DebugTag(
                      name: 'TranslateOptions.reading',
                      child: Text(
                        reading,
                        textDirection: TextDirection.ltr,
                        style: LugatType.bodyMd.copyWith(color: c.explanation),
                      ),
                    ),
                    null => null,
                  },
                  trailing: j == (_chosen[i] ?? 0)
                      ? Icon(Icons.check, color: c.primary)
                      : null,
                  onTap: () => Navigator.of(context).pop(j),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _chosen[i] = picked);
  }

  Future<void> _copy() async {
    final text = _resultText;
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) AppToast.show(context, TranslateScreen.copiedMessage);
  }

  Widget _output(SentenceView result) {
    final c = LugatColors.of(context);
    final rtl = result.toOttoman;
    final style = rtl
        ? ottomanTextStyle(
            context,
            LugatType.ottomanWord.copyWith(
              fontSize: 28,
              fontWeight: FontWeight.w400,
              color: c.primary,
            ),
          ).copyWith(height: 1.8)
        : LugatType.headlineLgMobile.copyWith(color: c.primary);
    final sourceStyle = rtl
        ? LugatType.headlineLgMobile
        : ottomanTextStyle(
            context,
            LugatType.ottomanWord.copyWith(fontSize: 26),
          ).copyWith(height: 1.5);
    _disposeRecognizers();
    final spans = <InlineSpan>[];
    for (final (i, w) in result.words.indexed) {
      final text = _text(i, w);
      if (!w.isWord) {
        spans.add(TextSpan(text: text));
      } else if (!w.found) {
        final arabic = containsArabicScript(w.source);
        spans.add(
          TextSpan(
            text: text,
            style: (arabic == rtl ? style : sourceStyle).copyWith(
              color: c.error,
            ),
          ),
        );
      } else if (w.ambiguous) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => _choose(i, w, style, rtl);
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: text,
            recognizer: recognizer,
            mouseCursor: SystemMouseCursors.click,
            style: TextStyle(
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.dotted,
              decorationColor: c.primary,
              decorationThickness: 2,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: text));
      }
    }
    final notes = [
      if (result.words.any((w) => w.isWord && w.ambiguous))
        TranslateScreen.ambiguousNote,
      if (result.words.any((w) => w.isWord && !w.found))
        TranslateScreen.notFoundNote,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DebugTag(
          name: 'TranslateOutput',
          child: Semantics(
            onLongPressHint: TranslateScreen.copyHint,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: _copy,
              child: Text.rich(
                TextSpan(style: style, children: spans),
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                textAlign: rtl ? TextAlign.right : TextAlign.left,
              ),
            ),
          ),
        ),
        if (notes.isNotEmpty) ...[
          const SizedBox(height: LugatSpacing.gutterLg),
          DebugTag(
            name: 'TranslateNotes',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final n in notes)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: LugatSpacing.gutterXs,
                    ),
                    child: Text(
                      n,
                      style: LugatType.labelSm.copyWith(color: c.explanation),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = LugatColors.of(context);
    final result = _shown;
    const padding = EdgeInsets.fromLTRB(
      LugatSpacing.pageMargin,
      LugatSpacing.gutterXl,
      LugatSpacing.pageMargin,
      LugatSpacing.gutterXl,
    );
    final Widget page;
    if (_openError != null) {
      page = Center(child: Text('${TranslateScreen.openError}: $_openError'));
    } else if (_fieldEmpty) {
      page = Center(
        child: DebugTag(
          name: 'TranslatePrompt',
          child: RotatingPrompt(
            prompts: TranslateScreen.prompts,
            interval: SearchScreen.promptInterval,
            fade: SearchScreen.promptFade,
            style: LugatType.bodyLg.copyWith(
              color: c.explanation,
              fontFamilyFallback: const [LugatFonts.ottoman],
            ),
          ),
        ),
      );
    } else if (result == null) {
      page = const SizedBox.shrink();
    } else {
      page = Align(alignment: Alignment.topCenter, child: _output(result));
    }
    final titleStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
      color: c.primary,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation('wght', 700)],
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverAppBar(
                    floating: true,
                    centerTitle: true,
                    title: DebugTag(
                      name: 'AppBar.title',
                      child: Text(TranslateScreen.title, style: titleStyle),
                    ),
                  ),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: LugatSpacing.maxContentWidth,
                            ),
                            child: Padding(padding: padding, child: page),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: LugatSpacing.maxContentWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LugatSpacing.pageMargin,
                    LugatSpacing.gutterSm,
                    LugatSpacing.pageMargin,
                    LugatSpacing.gutterSm + LugatSpacing.gutterLg,
                  ),
                  child: LugatSearchBar(
                    controller: _controller,
                    onChanged: _onChanged,
                    onSubmitted: _run,
                    inputLimit: TranslateScreen.maxLength,
                    maxLines: TranslateScreen.maxLines,
                    hintText: TranslateScreen.placeholder,
                    buttonSemantics: TranslateScreen.buttonLabel,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
