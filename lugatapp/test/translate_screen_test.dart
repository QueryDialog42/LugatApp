import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/data/dictionary.dart';
import 'package:lugatapp/data/settings.dart';
import 'package:lugatapp/ui/components/app_toast.dart';
import 'package:lugatapp/ui/debug_mode.dart';
import 'package:lugatapp/ui/search_screen.dart';
import 'package:lugatapp/ui/settings_scope.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';
import 'package:lugatapp/ui/theme/tokens.dart';
import 'package:lugatapp/ui/translate_screen.dart';

class _FakeDictionary implements Dictionary {
  @override
  bool awaitsSuffix(String query) => false;

  @override
  List<ResultView> search(String query) => const [];
}

class _FakeTranslator implements SentenceTranslator {
  final sentences = <String>[];

  @override
  SentenceView transliterate(String sentence) {
    sentences.add(sentence);
    if (sentence.contains("'l-")) {
      return const SentenceView(true, [
        WordView('Sahibü', isWord: true, options: ['صاحب']),
        WordView('', isWord: false, options: [' ']),
        WordView(
          "'l-Hayrât",
          isWord: true,
          options: ['الخيرات', 'الحيرتات'],
          readings: ['el-Hayrât', null],
        ),
      ]);
    }
    if (sentence.contains('kitabın')) {
      return const SentenceView(true, [
        WordView(
          'kitabın',
          isWord: true,
          options: ['کتابك', 'کتابڭ'],
          readings: ['kitâbın', 'kitâbın'],
        ),
      ]);
    }
    if (sentence.contains('ک')) {
      return const SentenceView(false, [
        WordView('کتابی', isWord: true, options: ['kitâbı', 'Kitâbî']),
      ]);
    }
    return const SentenceView(true, [
      WordView(
        'Ben',
        isWord: true,
        options: ['بن', 'بك'],
        readings: ['ben', 'beñ'],
      ),
      WordView(' ', isWord: false, options: [' ']),
      WordView('Zeynep', isWord: true, options: []),
      WordView(' ', isWord: false, options: [' ']),
      WordView('okudum', isWord: true, options: ['اوقودم']),
      WordView(',', isWord: false, options: ['،']),
    ]);
  }
}

Widget _app(Widget home) =>
    MaterialApp(theme: lugatTheme(Brightness.dark), home: home);

Finder get _output => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is DebugTag && w.name == 'TranslateOutput',
  ),
  matching: find.byType(RichText),
);

TextStyle _sentenceStyle(WidgetTester t) {
  final root = t.widget<RichText>(_output).text as TextSpan;
  return (root.children!.single as TextSpan).style!;
}

TextSpan _span(WidgetTester t, String text) {
  final rich = t.widget<RichText>(
    find
        .byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().contains(text),
        )
        .last,
  );
  TextSpan? found;
  rich.text.visitChildren((span) {
    if (span is TextSpan && span.text == text) {
      found = span;
      return false;
    }
    return true;
  });
  return found!;
}

void main() {
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    AppToast.dismiss();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('the search screen opens the translate screen', (t) async {
    await t.pumpWidget(
      _app(
        SearchScreen(
          dictionary: _FakeDictionary(),
          translator: _FakeTranslator(),
        ),
      ),
    );
    await t.tap(find.byTooltip(SearchScreen.translateTooltip));
    await t.pumpAndSettle();
    expect(find.byType(TranslateScreen), findsOneWidget);
    expect(find.text(TranslateScreen.prompt), findsOneWidget);
  });

  testWidgets('the prompt changes every interval, in order, and wraps '
      'around', (t) async {
    await t.pumpWidget(
      _app(
        TranslateScreen(
          translator: _FakeTranslator(),
          liveDelay: Duration.zero,
        ),
      ),
    );
    const prompts = TranslateScreen.prompts;
    expect(prompts, [
      TranslateScreen.prompt,
      'Cümleyi olduğu gibi yazın',
      'Osmanlıca veya Latin yazabilirsiniz',
      'Hızlı, ücretsiz, çevrimdışı',
    ]);
    expect(find.text(TranslateScreen.prompt), findsOneWidget);
    final start = t.binding.clock.now();
    Future<void> nextPrompt(int i) async {
      final tick = start.add(SearchScreen.promptInterval * i);
      await t.pump(tick.difference(t.binding.clock.now()));
      await t.pumpAndSettle();
    }

    for (var i = 1; i <= prompts.length; i++) {
      await nextPrompt(i);
      expect(find.text(prompts[i % prompts.length]), findsOneWidget);
      expect(find.text(prompts[i - 1]), findsNothing);
    }

    await t.enterText(find.byType(TextField), 'Ben');
    await t.pump();
    expect(find.text(prompts.first), findsNothing);
    await t.enterText(find.byType(TextField), '');
    await t.pump();
    expect(find.text(TranslateScreen.prompt), findsOneWidget);
  });

  testWidgets('without a translator the button is hidden', (t) async {
    await t.pumpWidget(_app(SearchScreen(dictionary: _FakeDictionary())));
    expect(find.byTooltip(SearchScreen.translateTooltip), findsNothing);
  });

  testWidgets('a Latin sentence is shown right to left in Ottoman', (t) async {
    final translator = _FakeTranslator();
    await t.pumpWidget(
      _app(TranslateScreen(translator: translator, liveDelay: Duration.zero)),
    );
    await t.enterText(find.byType(TextField), ' Ben Zeynep okudum, ');
    await t.pump();

    expect(translator.sentences.last, 'Ben Zeynep okudum,');
    expect(find.text(TranslateScreen.prompt), findsNothing);
    final text = t.widget<RichText>(_output);
    expect(text.text.toPlainText(), 'بن Zeynep اوقودم،');
    expect(text.textDirection, TextDirection.rtl);

    expect(_span(t, 'بن').recognizer, isNotNull);
    expect(_span(t, 'بن').style!.decoration, TextDecoration.underline);
    expect(_sentenceStyle(t).color, LugatColors.dark.primary);
    expect(_span(t, 'بن').style?.color, isNull);
    expect(_span(t, 'Zeynep').style!.color, LugatColors.dark.error);
    expect(_span(t, 'Zeynep').recognizer, isNull);
    expect(find.text(TranslateScreen.ambiguousNote), findsOneWidget);
    expect(find.text(TranslateScreen.notFoundNote), findsOneWidget);
  });

  testWidgets('an Ottoman sentence is shown left to right in Latin', (t) async {
    await t.pumpWidget(
      _app(
        TranslateScreen(
          translator: _FakeTranslator(),
          liveDelay: Duration.zero,
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'کتابی');
    await t.pump();
    final text = t.widget<RichText>(_output);
    expect(text.text.toPlainText(), 'kitâbı');
    expect(text.textDirection, TextDirection.ltr);
    expect(_sentenceStyle(t).color, LugatColors.dark.primary);
    expect(find.text(TranslateScreen.notFoundNote), findsNothing);
  });

  testWidgets('tapping an underlined word chooses another spelling', (t) async {
    await t.pumpWidget(
      _app(
        TranslateScreen(
          translator: _FakeTranslator(),
          liveDelay: Duration.zero,
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'Ben Zeynep okudum,');
    await t.pump();

    (_span(t, 'بن').recognizer! as dynamic).onTap();
    await t.pumpAndSettle();
    expect(find.text(TranslateScreen.optionsTitle), findsOneWidget);
    expect(find.text('ben'), findsOneWidget);
    expect(find.text('beñ'), findsOneWidget);
    await t.tap(find.text('بك'));
    await t.pumpAndSettle();

    expect(t.widget<RichText>(_output).text.toPlainText(), 'بك Zeynep اوقودم،');
  });

  Future<void> showKafINuni(WidgetTester t, String? font) async {
    final dir = Directory.systemTemp.createTempSync('lugat_font');
    addTearDown(() => dir.deleteSync(recursive: true));
    final settings = (await t.runAsync(
      () => AppSettings.fromFile(File('${dir.path}/settings.json')),
    ))!;
    settings.ottomanFont = font;
    await t.pumpWidget(
      SettingsScope(
        notifier: settings,
        child: _app(
          TranslateScreen(
            translator: _FakeTranslator(),
            liveDelay: Duration.zero,
          ),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'kitabın');
    await t.pump();
  }

  Future<void> chooseKafINuni(WidgetTester t, String? font) async {
    await showKafINuni(t, font);
    (_span(t, 'کتابك').recognizer! as dynamic).onTap();
    await t.pumpAndSettle();
  }

  testWidgets('a chosen kâf-ı nûnî spelling keeps a font that has ڭ', (
    t,
  ) async {
    await chooseKafINuni(t, LugatFonts.nastaliqSample);
    expect(
      t.widget<Text>(find.text('کتابڭ')).style!.fontFamily,
      LugatFonts.nastaliqSample,
    );
    await t.tap(find.text('کتابڭ'));
    await t.pumpAndSettle();

    expect(t.widget<RichText>(_output).text.toPlainText(), 'کتابڭ');
    expect(_span(t, 'کتابڭ').style!.fontFamily, isNull);
  });

  testWidgets("in Rık'a no kâf-ı nûnî spelling is offered", (t) async {
    await showKafINuni(t, LugatFonts.ruqaaSample);
    expect(t.widget<RichText>(_output).text.toPlainText(), 'کتابك');
    expect(_span(t, 'کتابك').recognizer, isNull);
    expect(find.text(TranslateScreen.ambiguousNote), findsNothing);
  });

  testWidgets('a split article construction joins and stays choosable', (
    t,
  ) async {
    await t.pumpWidget(
      _app(
        TranslateScreen(
          translator: _FakeTranslator(),
          liveDelay: Duration.zero,
        ),
      ),
    );
    await t.enterText(find.byType(TextField), "Sahibü'l-Hayrât");
    await t.pump();
    expect(t.widget<RichText>(_output).text.toPlainText(), 'صاحب الخيرات');

    (_span(t, 'الخيرات').recognizer! as dynamic).onTap();
    await t.pumpAndSettle();
    expect(find.text('el-Hayrât'), findsOneWidget);
    await t.tap(find.text('الحيرتات'));
    await t.pumpAndSettle();
    expect(t.widget<RichText>(_output).text.toPlainText(), 'صاحب الحيرتات');
  });

  testWidgets('long-pressing the result copies it', (t) async {
    await t.pumpWidget(
      _app(
        TranslateScreen(
          translator: _FakeTranslator(),
          liveDelay: Duration.zero,
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'Ben Zeynep okudum,');
    await t.pump();
    await t.longPress(_output);
    await t.pump();

    final copy = calls.singleWhere((c) => c.method == 'Clipboard.setData');
    expect(
      (copy.arguments as Map<Object?, Object?>)['text'],
      'بن Zeynep اوقودم،',
    );
    expect(find.text(TranslateScreen.copiedMessage), findsOneWidget);
    await t.pump(AppToast.visibleFor);
    await t.pumpAndSettle();
  });

  testWidgets('long-pressing an underlined word copies the whole result', (
    t,
  ) async {
    await t.pumpWidget(
      _app(
        TranslateScreen(
          translator: _FakeTranslator(),
          liveDelay: Duration.zero,
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'Ben Zeynep okudum,');
    await t.pump();
    await t.longPressAt(t.getTopRight(_output) + const Offset(-8, 16));
    await t.pump();

    final copy = calls.singleWhere((c) => c.method == 'Clipboard.setData');
    expect(
      (copy.arguments as Map<Object?, Object?>)['text'],
      'بن Zeynep اوقودم،',
    );
    expect(find.text(TranslateScreen.optionsTitle), findsNothing);
    await t.pump(AppToast.visibleFor);
    await t.pumpAndSettle();
  });

  testWidgets('a sentence typed before the translator opens runs later', (
    t,
  ) async {
    final translator = _FakeTranslator();
    await t.pumpWidget(
      _app(
        TranslateScreen(
          translator: Future.delayed(
            const Duration(milliseconds: 10),
            () => translator,
          ),
          liveDelay: Duration.zero,
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'کتابی');
    await t.pump();
    expect(translator.sentences, isEmpty);
    await t.pump(const Duration(milliseconds: 20));
    expect(translator.sentences, ['کتابی']);
    expect(t.widget<RichText>(_output).text.toPlainText(), 'kitâbı');
  });
}
