import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugat_core/lugat_core.dart';
import 'package:lugatapp/data/dictionary.dart';
import 'package:lugatapp/ui/components/entry_header.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';

import 'support/fonts.dart';

EntryView _e({
  String? latin = 'kitâb',
  String? arabic = 'کتاب',
  String? pos = 'noun',
  List<String> etymology = const [],
  List<SenseView> senses = const [],
  List<SourceView> sources = const [],
}) => EntryView(
  id: 1,
  arabic: arabic,
  arabicVocalized: const [],
  latin: latin,
  pos: pos,
  etymology: etymology,
  senses: senses,
  sources: sources,
);

ResultView _r(List<EntryView> es) => ResultView(MatchGroup.exactSpelling, es);

void main() {
  group('EntryHeaderData', () {
    test('one sense is plain; several are numbered', () {
      final one = EntryHeaderData.fromResult(
        _r([
          _e(
            etymology: ['Arapça'],
            senses: [
              const SenseView(['yazı'], []),
            ],
          ),
        ]),
      );
      expect(one.latin, 'kitâb');
      expect(one.ottoman, 'کتاب');
      expect(one.meta, 'Arapça • İsim');
      expect(one.lines, [const EntryLine('yazı')]);

      final two = EntryHeaderData.fromResult(
        _r([
          _e(
            senses: [
              const SenseView(['a', 'b'], []),
              const SenseView(['c'], ['kütüb']),
            ],
          ),
        ]),
      );
      expect(two.lines, [
        const EntryLine('1. a; b'),
        const EntryLine('2. c (bkz. kütüb)'),
      ]);
    });

    test('merged entries with the same meta pool their senses', () {
      final d = EntryHeaderData.fromResult(
        _r([
          _e(
            senses: [
              const SenseView(['a'], []),
            ],
          ),
          _e(
            arabic: 'كتاب',
            senses: [
              const SenseView(['b'], []),
            ],
          ),
        ]),
      );
      expect(d.meta, '— • İsim');
      expect(d.lines, [const EntryLine('1. a'), const EntryLine('2. b')]);
    });

    test('merged entries with different word classes get group labels', () {
      final d = EntryHeaderData.fromResult(
        _r([
          _e(
            pos: 'adj',
            senses: [
              const SenseView(['a'], []),
            ],
          ),
          _e(
            senses: [
              const SenseView(['b'], []),
              const SenseView(['c'], []),
            ],
          ),
        ]),
      );
      expect(d.meta, '— • Sıfat');
      expect(d.lines, [
        const EntryLine('a'),
        const EntryLine('— • İsim', isLabel: true),
        const EntryLine('1. b'),
        const EntryLine('2. c'),
      ]);
    });

    test('entries without senses show no lines', () {
      final d = EntryHeaderData.fromResult(
        _r([
          _e(
            sources: const [
              SourceView('Lugat-ı Remzi (1888)', 'public domain'),
            ],
          ),
          _e(),
        ]),
      );
      expect(d.meta, '— • İsim');
      expect(d.lines, isEmpty);
    });

    test('senses mapped through translation tables end with a note', () {
      final d = EntryHeaderData.fromResult(
        _r([
          _e(
            senses: [
              const SenseView(['inci'], [], tags: [SenseView.pivotTag]),
              const SenseView([], ['بن'], tags: [SenseView.pivotTag]),
            ],
          ),
        ]),
      );
      expect(d.lines, [
        const EntryLine('1. inci'),
        const EntryLine('2. bkz. بن'),
        const EntryLine(EntryHeaderData.pivotNote, isLabel: true),
      ]);
    });

    test('a reference-only sense adds no note', () {
      final d = EntryHeaderData.fromResult(
        _r([
          _e(
            senses: [
              const SenseView([], ['بن'], tags: [SenseView.pivotTag]),
            ],
          ),
        ]),
      );
      expect(d.lines, [const EntryLine('bkz. بن')]);
    });

    test('a derived Latin query keeps the query as typed', () {
      final d = EntryHeaderData.fromResult(
        ResultView(MatchGroup.stripped, [_e()], derivedOttoman: 'کتابمدن'),
        query: ' kitabımdan ',
      );
      expect(d.latin, 'kitabımdan');
      expect(d.ottoman, 'کتابمدن');
    });

    test('a derived Ottoman query shows its Latin form', () {
      final d = EntryHeaderData.fromResult(
        ResultView(
          MatchGroup.stripped,
          [_e()],
          derivedOttoman: 'کتابلرمدن',
          derivedLatin: 'kitâblarımdan',
        ),
        query: 'كتابلرمدن',
      );
      expect(d.latin, 'kitâblarımdan');
      expect(d.ottoman, 'کتابلرمدن');
    });

    test('an Ottoman query without a Latin form shows the root', () {
      final d = EntryHeaderData.fromResult(
        ResultView(MatchGroup.stripped, [_e()], derivedOttoman: 'کتابدقجه'),
        query: 'كتابدقجه',
      );
      expect(d.latin, 'kitâb');
    });

    test('missing fields show placeholders', () {
      final d = EntryHeaderData.fromResult(
        _r([_e(latin: null, arabic: null, pos: null)]),
      );
      expect(d.latin, '—');
      expect(d.ottoman, '—');
      expect(d.meta, '— • — • çevrilemedi');
    });

    test('a word awaiting a suffix ends with a hyphen, without not found', () {
      final d = EntryHeaderData.awaitingSuffix(' yapd ');
      expect(d.latin, 'yapd-');
      expect(d.ottoman, isNull);
      expect(d.meta, EntryHeaderData.awaitingSuffixMeta);
      expect(d.lines, isEmpty);
      expect(EntryHeaderData.awaitingSuffix('یاپد').latin, 'یاپد-\u200F');
    });

    test('no result follows the HTML script', () {
      final d = EntryHeaderData.notFound('  xyz ');
      expect(d.latin, 'xyz');
      expect(d.ottoman, isNull);
      expect(d.meta, 'Kayıt bulunamadı');
      expect(d.lines, [const EntryLine(EntryHeaderData.notFoundMessage)]);
    });
  });

  group('EntryHeader layout with real fonts', () {
    setUpAll(loadAppFonts);

    Future<void> pump(WidgetTester t, EntryHeaderData d, double width) async {
      await t.pumpWidget(
        MaterialApp(
          theme: lugatTheme(Brightness.dark),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: EntryHeader(data: d),
              ),
            ),
          ),
        ),
      );
    }

    const short = EntryHeaderData(
      latin: 'Tevazu',
      ottoman: 'تواضع',
      meta: 'Arapça • İsim',
      lines: [],
    );

    testWidgets('short words share a baseline: Latin left, Ottoman right', (
      t,
    ) async {
      await pump(t, short, 400);
      final latin = t.getRect(find.text('Tevazu'));
      final ottoman = t.getRect(find.text('تواضع'));
      expect(latin.left, 0);
      expect(ottoman.right, 400);
      double baseline(String text) {
        final box = t.renderObject<RenderBox>(find.text(text));
        return box.localToGlobal(Offset.zero).dy +
            box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
      }

      expect(baseline('تواضع'), closeTo(baseline('Tevazu'), 0.01));
      expect(find.byType(BaselineWrapRow), findsOneWidget);
    });

    testWidgets('long words wrap the Ottoman spelling below', (t) async {
      const long = EntryHeaderData(
        latin: 'kütübhâne-i umûmî',
        ottoman: 'کتبخانۀ عمومی',
        meta: '',
        lines: [],
      );
      await pump(t, long, 400);
      final latin = t.getRect(find.text('kütübhâne-i umûmî'));
      final ottoman = t.getRect(find.text('کتبخانۀ عمومی'));
      expect(ottoman.top, greaterThanOrEqualTo(latin.bottom + 16));
      expect(ottoman.left, 0);
    });

    testWidgets('no-result state shows no Ottoman text', (t) async {
      await pump(t, EntryHeaderData.notFound('xyz'), 400);
      expect(find.text('xyz'), findsOneWidget);
      expect(find.byType(BaselineWrapRow), findsNothing);
    });
  });
}
