import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugat_core/lugat_core.dart';
import 'package:lugatapp/data/dictionary.dart';
import 'package:lugatapp/data/settings.dart';
import 'package:lugatapp/data/update_check.dart';
import 'package:lugatapp/ui/components/app_toast.dart';
import 'package:lugatapp/ui/components/entry_header.dart';
import 'package:lugatapp/ui/debug_mode.dart';
import 'package:lugatapp/ui/search_screen.dart';
import 'package:lugatapp/ui/settings_scope.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';
import 'package:lugatapp/ui/theme/tokens.dart';

class _FakeDictionary implements Dictionary {
  @override
  bool awaitsSuffix(String query) => false;

  final queries = <String>[];

  @override
  List<ResultView> search(String query) {
    queries.add(query);
    if (query != 'klm') return const [];
    return const [
      ResultView(MatchGroup.skeletonCompatible, [
        EntryView(
          id: 1,
          arabic: 'قلم',
          arabicVocalized: [],
          latin: 'kalem',
          pos: 'noun',
          etymology: [],
          senses: [],
          sources: [SourceView('Lugat-ı Remzi (1888)', 'public domain')],
        ),
      ]),
      ResultView(MatchGroup.skeletonCompatible, [
        EntryView(
          id: 2,
          arabic: null,
          arabicVocalized: [],
          latin: null,
          pos: 'xyz',
          etymology: ['Arapça'],
          senses: [
            SenseView(['söz', 'kelime'], []),
            SenseView(['ikinci'], ['kelâm']),
          ],
          sources: [SourceView('src2', 'GFDL')],
        ),
      ]),
    ];
  }
}

class _FontDictionary implements Dictionary {
  @override
  bool awaitsSuffix(String query) => false;

  @override
  List<ResultView> search(String query) => const [
    ResultView(MatchGroup.skeletonCompatible, [
      EntryView(
        id: 1,
        arabic: 'قلم',
        arabicVocalized: [],
        latin: 'kalem',
        pos: 'noun',
        etymology: [],
        senses: [
          SenseView(['yazı aracı'], []),
        ],
        sources: [],
      ),
    ]),
    ResultView(MatchGroup.skeletonCompatible, [
      EntryView(
        id: 2,
        arabic: 'علم',
        arabicVocalized: ['عِلْم'],
        latin: 'ilim',
        pos: 'noun',
        etymology: [],
        senses: [
          SenseView(['bilgi'], []),
        ],
        sources: [],
      ),
    ]),
  ];
}

class _TapDictionary implements Dictionary {
  @override
  bool awaitsSuffix(String query) => false;

  final queries = <String>[];

  static EntryView _entry(int id, String? arabic, String? latin) => EntryView(
    id: id,
    arabic: arabic,
    arabicVocalized: const [],
    latin: latin,
    pos: 'noun',
    etymology: const [],
    senses: const [],
    sources: const [SourceView('src', 'CC BY-SA')],
  );

  @override
  List<ResultView> search(String query) {
    queries.add(query);
    return [
      ResultView(MatchGroup.exactSpelling, [_entry(1, null, query)]),
      ResultView(MatchGroup.skeletonCompatible, [
        _entry(2, 'علم', 'ilim'),
        _entry(3, 'قلم', null),
        _entry(4, null, null),
      ]),
    ];
  }
}

class _ScrollDictionary implements Dictionary {
  @override
  bool awaitsSuffix(String query) => false;

  @override
  List<ResultView> search(String query) => [
    for (final (i, r) in _FakeDictionary().search('klm').indexed)
      i == 0
          ? ResultView(r.group, [
              EntryView(
                id: r.entries.single.id,
                arabic: r.entries.single.arabic,
                arabicVocalized: const [],
                latin: r.entries.single.latin,
                pos: r.entries.single.pos,
                etymology: const [],
                senses: const [
                  SenseView(['yazı aracı'], []),
                ],
                sources: const [],
              ),
            ])
          : r,
  ];
}

class _DerivedDictionary implements Dictionary {
  @override
  bool awaitsSuffix(String query) => false;

  @override
  List<ResultView> search(String query) => const [
    ResultView(MatchGroup.stripped, [
      EntryView(
        id: 1,
        arabic: 'کتاب',
        arabicVocalized: [],
        latin: 'kitâb',
        pos: 'noun',
        etymology: [],
        senses: [
          SenseView(['kitap'], []),
        ],
        sources: [],
      ),
    ], derivedOttoman: 'کتابمدن'),
    ResultView(MatchGroup.skeletonCompatible, [
      EntryView(
        id: 2,
        arabic: 'كتب',
        arabicVocalized: [],
        latin: 'kütüb',
        pos: 'noun',
        etymology: [],
        senses: [],
        sources: [],
      ),
    ]),
  ];
}

class _SuffixDictionary implements Dictionary {
  @override
  bool awaitsSuffix(String query) => query == 'yapd';

  @override
  List<ResultView> search(String query) => const [];
}

void main() {
  testWidgets('launch shows no entry; typing shows the best result on top', (
    t,
  ) async {
    final dict = _FakeDictionary();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: dict),
      ),
    );
    expect(find.text('Kayıt bulunamadı'), findsNothing);
    expect(find.byType(EntryHeader), findsNothing);
    await t.enterText(find.byType(TextField), ' klm ');
    await t.pump();

    expect(dict.queries.last, 'klm');
    final header = find.byType(EntryHeader);
    expect(header, findsOneWidget);
    Finder inHeader(String text) =>
        find.descendant(of: header, matching: find.text(text));
    expect(inHeader('kalem'), findsOneWidget);
    expect(inHeader('قلم'), findsOneWidget);
    expect(inHeader('— • İsim'), findsOneWidget);
    expect(find.textContaining('Kaynak:'), findsNothing);
    expect(find.textContaining('anlam yok'), findsNothing);
    expect(
      find.descendant(
        of: header,
        matching: find.byWidgetPredicate(
          (w) => w is DebugTag && w.name == 'EntryHeader.senses',
        ),
      ),
      findsNothing,
    );
    expect(find.text('—'), findsOneWidget);
    expect(find.text('— (çevrilemedi)'), findsOneWidget);
    expect(find.text('Arapça • xyz'), findsOneWidget);
    expect(find.text('1. söz; kelime'), findsOneWidget);
    expect(find.text('2. ikinci (bkz. kelâm)'), findsOneWidget);
  });

  testWidgets('result tiles use the Ottoman font chosen in the dialog', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('lugat_result_font');
    addTearDown(() => dir.deleteSync(recursive: true));
    final settings = (await t.runAsync(
      () => AppSettings.fromFile(File('${dir.path}/settings.json')),
    ))!;
    settings.ottomanFont = LugatFonts.ruqaaSample;
    await t.pumpWidget(
      SettingsScope(
        notifier: settings,
        child: MaterialApp(
          theme: lugatTheme(Brightness.dark),
          home: SearchScreen(dictionary: _FontDictionary()),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'klm');
    await t.pump();
    final block = find.byWidgetPredicate(
      (w) => w is DebugTag && w.name == 'Entry #2',
    );
    final arabic = t.widget<Text>(
      find.descendant(of: block, matching: find.text('علم')),
    );
    expect(arabic.style!.fontFamily, LugatFonts.ruqaaSample);
    expect(arabic.style!.fontSize, 24);
    final vocalized = t.widget<Text>(
      find.descendant(of: block, matching: find.text('عِلْم')),
    );
    expect(vocalized.style!.fontFamily, LugatFonts.ruqaaSample);
    expect(vocalized.style!.fontSize, 20);
  });

  testWidgets('a derived query shows its Ottoman form in the header only', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: _DerivedDictionary()),
      ),
    );
    await t.enterText(find.byType(TextField), 'ktbmdn');
    await t.pump();
    final header = find.byType(EntryHeader);
    final derived = t.widget<Text>(
      find.descendant(of: header, matching: find.text('کتابمدن')),
    );
    expect(derived.textDirection, TextDirection.rtl);
    expect(derived.style!.fontFamily, LugatFonts.ottoman);
    expect(
      find.descendant(of: header, matching: find.text('ktbmdn')),
      findsOneWidget,
    );
    final tile = find.byWidgetPredicate(
      (w) => w is DebugTag && w.name == 'ResultTile 2 · skeletonCompatible',
    );
    expect(
      find.descendant(of: tile, matching: find.text('کتابمدن')),
      findsNothing,
    );
    expect(
      find.descendant(of: tile, matching: find.text('kütüb')),
      findsOneWidget,
    );
  });

  testWidgets('an empty field shows only the prompt, in the middle', (t) async {
    final dict = _FakeDictionary();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: dict),
      ),
    );
    final prompt = find.text(SearchScreen.prompt);
    expect(prompt, findsOneWidget);
    final scroll = t.getRect(find.byType(CustomScrollView));
    final appBarBottom = t.getRect(find.byType(AppBar)).bottom;
    final center = t.getCenter(prompt);
    expect(center.dx, closeTo(scroll.center.dx, 0.5));
    expect(center.dy, closeTo((appBarBottom + scroll.bottom) / 2, 0.5));

    await t.enterText(find.byType(TextField), 'klm');
    await t.pump();
    expect(prompt, findsNothing);
    expect(find.byType(EntryHeader), findsOneWidget);

    await t.enterText(find.byType(TextField), '  ');
    await t.pump();
    expect(prompt, findsOneWidget);
    expect(find.byType(EntryHeader), findsNothing);
    expect(find.text('Arapça • xyz'), findsNothing);
  });

  testWidgets('the prompt changes every interval, in order, and wraps '
      'around', (t) async {
    final dict = _FakeDictionary();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: dict),
      ),
    );
    const prompts = SearchScreen.prompts;
    expect(prompts.first, SearchScreen.prompt);
    final start = t.binding.clock.now();
    Future<void> nextPrompt(int i) async {
      final tick = start.add(SearchScreen.promptInterval * i);
      await t.pump(tick.difference(t.binding.clock.now()));
      await t.pumpAndSettle();
    }

    for (var i = 1; i <= prompts.length; i++) {
      await nextPrompt(i);
      final shown = prompts[i % prompts.length];
      final gone = prompts[i - 1];
      expect(find.text(shown), findsOneWidget);
      expect(find.text(gone), findsNothing);
    }

    await nextPrompt(prompts.length + 1);
    expect(find.text(prompts[1]), findsOneWidget);
    await t.enterText(find.byType(TextField), 'klm');
    await t.pump();
    expect(find.text(prompts[1]), findsNothing);
    await t.enterText(find.byType(TextField), '');
    await t.pump();
    expect(find.text(SearchScreen.prompt), findsOneWidget);
  });

  testWidgets('the old prompt fades out before the next one fades in', (
    t,
  ) async {
    final dict = _FakeDictionary();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: dict),
      ),
    );
    const prompts = SearchScreen.prompts;
    double opacity(String text) => t
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.text(text),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;

    await t.pump(SearchScreen.promptInterval);
    await t.pump(SearchScreen.promptFade ~/ 2);
    expect(opacity(prompts[0]), greaterThan(0));
    expect(opacity(prompts[1]), 0);

    await t.pump(SearchScreen.promptFade);
    expect(
      find.text(prompts[0]).evaluate().isEmpty || opacity(prompts[0]) == 0,
      isTrue,
    );
    expect(opacity(prompts[1]), greaterThan(0));

    await t.pumpAndSettle();
    expect(find.text(prompts[0]), findsNothing);
    expect(opacity(prompts[1]), 1);
  });

  testWidgets('sources stay closed until tapped', (t) async {
    final dict = _FakeDictionary();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: dict),
      ),
    );
    await t.enterText(find.byType(TextField), 'klm');
    await t.pump();
    expect(find.text('Kaynaklar'), findsOneWidget);
    expect(find.text('src2 · GFDL'), findsNothing);
    await t.tap(find.text('Kaynaklar'));
    await t.pumpAndSettle();
    expect(find.text('src2 · GFDL'), findsOneWidget);
    await t.tap(find.text('Kaynaklar'));
    await t.pumpAndSettle();
    expect(find.text('src2 · GFDL'), findsNothing);
  });

  testWidgets('reference names show only in debug mode', (t) async {
    final debug = ValueNotifier(false);
    addTearDown(debug.dispose);
    await t.pumpWidget(
      DebugMode(
        notifier: debug,
        child: MaterialApp(
          theme: lugatTheme(Brightness.dark),
          home: SearchScreen(dictionary: _FakeDictionary()),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'klm');
    await t.pump();
    Finder tagPaint() => find.descendant(
      of: find.byType(DebugTag),
      matching: find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.foregroundPainter.runtimeType.toString() == '_TagPainter',
      ),
    );
    expect(find.textContaining('skeleton'), findsNothing);
    expect(find.textContaining('#'), findsNothing);
    expect(tagPaint(), findsNothing);
    final names = {
      for (final e in t.widgetList<DebugTag>(find.byType(DebugTag))) e.name,
    };
    expect(
      names,
      containsAll([
        'AppBar.title',
        'AppBar.licenses',
        'EntryHeader · skeletonCompatible',
        'EntryHeader.latin',
        'EntryHeader.ottoman',
        'EntryHeader.meta',
        'ResultTile 2 · skeletonCompatible',
        'Entry #2',
        'SearchBar',
        'SearchBar.input',
        'SearchBar.button',
      ]),
    );
    final size = t.getSize(find.byType(EntryHeader));

    debug.value = true;
    await t.pump();
    expect(tagPaint(), findsWidgets);
    expect(t.getSize(find.byType(EntryHeader)), size);
  });

  testWidgets('the app bar shows a centered bold LÜGÂT and scrolls away', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: _FakeDictionary()),
      ),
    );
    final bar = t.widget<SliverAppBar>(find.byType(SliverAppBar));
    expect(bar.floating, isTrue);
    expect(bar.pinned, isFalse);
    expect(bar.centerTitle, isTrue);
    final title = t.widget<Text>(find.text(SearchScreen.title));
    expect(title.style!.color, LugatColors.dark.primary);
    expect(title.style!.fontWeight, FontWeight.w700);
    expect(find.text('Lügat'), findsNothing);
  });

  testWidgets('scrolling long results down hides the app bar, up shows it', (
    t,
  ) async {
    t.view.physicalSize = const Size(400, 500);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: _ScrollDictionary()),
      ),
    );
    await t.enterText(find.byType(TextField), 'klm');
    await t.pump();
    final scroll = find.byType(CustomScrollView);
    expect(t.getRect(find.byType(AppBar)).bottom, greaterThan(0));
    await t.drag(scroll, const Offset(0, -300));
    await t.pumpAndSettle();
    expect(find.byType(AppBar).hitTestable(), findsNothing);
    await t.drag(scroll, const Offset(0, 60));
    await t.pumpAndSettle();
    expect(find.byType(AppBar).hitTestable(), findsOneWidget);
  });

  testWidgets('a query with no results says so', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: _FakeDictionary()),
      ),
    );
    await t.enterText(find.byType(TextField), 'abc');
    await t.pump();
    expect(find.text('Kayıt bulunamadı'), findsOneWidget);
    expect(find.text('abc'), findsWidgets);
    expect(find.text(EntryHeaderData.notFoundMessage), findsOneWidget);
  });

  testWidgets('a word cut off inside a suffix waits instead of not found', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: _SuffixDictionary()),
      ),
    );
    await t.enterText(find.byType(TextField), 'yapd');
    await t.pump();
    expect(find.text('yapd-'), findsOneWidget);
    expect(find.text(EntryHeaderData.awaitingSuffixMeta), findsOneWidget);
    expect(find.text('Kayıt bulunamadı'), findsNothing);
    expect(find.text(EntryHeaderData.notFoundMessage), findsNothing);

    await t.enterText(find.byType(TextField), 'yapdx');
    await t.pump();
    expect(find.text(EntryHeaderData.awaitingSuffixMeta), findsNothing);
    expect(find.text('Kayıt bulunamadı'), findsOneWidget);
  });

  testWidgets('searches live from 2 characters, and on submit', (t) async {
    final dict = _FakeDictionary();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: dict),
      ),
    );
    await t.enterText(find.byType(TextField), 'k');
    await t.pump();
    expect(dict.queries, isEmpty);
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pump();
    expect(dict.queries, ['k']);
    await t.enterText(find.byType(TextField), 'kl');
    await t.pump();
    expect(dict.queries, ['k', 'kl']);
  });

  testWidgets('Arabic input switches the field to right-to-left', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: _FakeDictionary()),
      ),
    );
    await t.enterText(find.byType(TextField), 'قلم');
    await t.pump();
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.textDirection, TextDirection.rtl);
  });

  testWidgets('tapping a result tile entry searches its spelling', (t) async {
    final dict = _TapDictionary();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: dict),
      ),
    );
    await t.enterText(find.byType(TextField), 'kalem');
    await t.pump();
    expect(dict.queries.last, 'kalem');

    await t.tap(find.text('ilim'));
    await t.pump();
    expect(dict.queries.last, 'ilim');
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'ilim');
    expect(field.focusNode!.hasFocus, isFalse);
    expect(
      find.descendant(
        of: find.byType(EntryHeader),
        matching: find.text('ilim'),
      ),
      findsOneWidget,
    );

    await t.tap(find.text('قلم'));
    await t.pump();
    expect(dict.queries.last, 'قلم');
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'قلم');

    final count = dict.queries.length;
    final empty = find.byWidgetPredicate(
      (w) => w is DebugTag && w.name == 'Entry #4',
    );
    await t.tap(
      find.descendant(of: empty, matching: find.text('— (çevrilemedi)')),
      warnIfMissed: false,
    );
    await t.pump();
    expect(dict.queries.length, count);
  });

  testWidgets('tapping sources inside a tappable entry does not search', (
    t,
  ) async {
    final dict = _TapDictionary();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: dict),
      ),
    );
    await t.enterText(find.byType(TextField), 'kalem');
    await t.pump();
    final count = dict.queries.length;
    final entry = find.byWidgetPredicate(
      (w) => w is DebugTag && w.name == 'Entry #2',
    );
    await t.tap(find.descendant(of: entry, matching: find.text('Kaynaklar')));
    await t.pumpAndSettle();
    expect(dict.queries.length, count);
    expect(
      find.descendant(of: entry, matching: find.text('src · CC BY-SA')),
      findsOneWidget,
    );
  });

  testWidgets('the screen shows before the dictionary opens; a query typed '
      'meanwhile runs when it arrives', (t) async {
    final dict = _FakeDictionary();
    final opening = Completer<Dictionary>();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: opening.future),
      ),
    );
    expect(find.text(SearchScreen.prompt), findsOneWidget);
    await t.enterText(find.byType(TextField), 'kl');
    await t.pump();
    await t.enterText(find.byType(TextField), 'klm');
    await t.pump();
    expect(find.byType(EntryHeader), findsNothing);

    opening.complete(dict);
    await t.pump();
    expect(dict.queries, ['klm']);
    expect(
      find.descendant(
        of: find.byType(EntryHeader),
        matching: find.text('kalem'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('clearing the field before the dictionary opens drops the '
      'query', (t) async {
    final dict = _FakeDictionary();
    final opening = Completer<Dictionary>();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: opening.future),
      ),
    );
    await t.enterText(find.byType(TextField), 'klm');
    await t.pump();
    await t.enterText(find.byType(TextField), '');
    await t.pump();
    opening.complete(dict);
    await t.pump();
    expect(dict.queries, isEmpty);
    expect(find.text(SearchScreen.prompt), findsOneWidget);
  });

  testWidgets('a dictionary that fails to open says so', (t) async {
    final opening = Completer<Dictionary>();
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.dark),
        home: SearchScreen(dictionary: opening.future),
      ),
    );
    opening.completeError(StateError('bozuk'));
    await t.pump();
    expect(find.textContaining('${SearchScreen.openError}: '), findsOneWidget);
    expect(find.textContaining('bozuk'), findsOneWidget);
    expect(find.text(SearchScreen.prompt), findsNothing);
  });

  group('update check', () {
    tearDown(AppToast.dismiss);

    Future<List<Uri>> pumpWith(
      WidgetTester t,
      Future<bool> Function()? check,
    ) async {
      final opened = <Uri>[];
      await t.pumpWidget(
        MaterialApp(
          theme: lugatTheme(Brightness.dark),
          home: SearchScreen(
            dictionary: _FakeDictionary(),
            checkForUpdate: check,
            openUrl: (url) async {
              opened.add(url);
              return true;
            },
          ),
        ),
      );
      await t.pump();
      await t.pump(AppToast.transition);
      return opened;
    }

    testWidgets('a newer release shows the message; tapping opens the APK', (
      t,
    ) async {
      final opened = await pumpWith(t, () async => true);
      expect(find.text(SearchScreen.updateMessage), findsOneWidget);

      await t.tap(find.text(SearchScreen.updateMessage));
      await t.pumpAndSettle();
      expect(opened, [UpdateCheck.downloadUrl]);
      expect(find.text(SearchScreen.updateMessage), findsNothing);
    });

    testWidgets('the message stays for updateMessageFor', (t) async {
      await pumpWith(t, () async => true);
      await t.pump(AppToast.visibleFor);
      expect(find.text(SearchScreen.updateMessage), findsOneWidget);
      await t.pump(SearchScreen.updateMessageFor);
      await t.pumpAndSettle();
      expect(find.text(SearchScreen.updateMessage), findsNothing);
    });

    testWidgets('no message when there is no newer release', (t) async {
      await pumpWith(t, () async => false);
      expect(find.text(SearchScreen.updateMessage), findsNothing);
    });

    testWidgets('no message when the check fails', (t) async {
      await pumpWith(t, () async => throw const SocketException('offline'));
      expect(find.text(SearchScreen.updateMessage), findsNothing);
    });

    testWidgets('no message when there is no check', (t) async {
      await pumpWith(t, null);
      expect(find.text(SearchScreen.updateMessage), findsNothing);
    });
  });
}
