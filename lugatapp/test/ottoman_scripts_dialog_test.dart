import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/data/settings.dart';
import 'package:lugatapp/ui/components/entry_header.dart';
import 'package:lugatapp/ui/components/ottoman_scripts_dialog.dart';
import 'package:lugatapp/data/dictionary.dart';
import 'package:lugatapp/ui/settings_scope.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';
import 'package:lugatapp/ui/theme/tokens.dart';

import 'support/fonts.dart';

Widget _header(String? ottoman) => MaterialApp(
  theme: lugatTheme(Brightness.dark),
  home: Scaffold(
    body: SingleChildScrollView(
      child: EntryHeader(
        data: EntryHeaderData(
          latin: 'kalem',
          ottoman: ottoman,
          meta: '— • İsim',
          lines: const [EntryLine('yazı aracı')],
        ),
      ),
    ),
  ),
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('tapping the Ottoman spelling shows it in five fonts', (
    t,
  ) async {
    await t.pumpWidget(_header('قلم'));
    expect(find.byType(OttomanScriptsDialog), findsNothing);
    await t.tap(find.text('قلم'));
    await t.pumpAndSettle();

    final dialog = find.byType(OttomanScriptsDialog);
    expect(dialog, findsOneWidget);
    final samples = t
        .widgetList<Text>(
          find.descendant(of: dialog, matching: find.text('قلم')),
        )
        .toList();
    expect(
      [for (final s in samples) s.style!.fontFamily],
      [
        LugatFonts.naskhSample,
        LugatFonts.dejavuSample,
        LugatFonts.ruqaaSample,
        LugatFonts.nastaliqSample,
        LugatFonts.thuluthSample,
      ],
    );
    for (final s in samples) {
      expect(s.style!.fontSize, greaterThan(LugatType.displayLg.fontSize!));
      expect(s.textDirection, TextDirection.rtl);
    }
    expect(find.text("Rık'a · Aref Ruqaa"), findsOneWidget);
    expect(find.text('Nesih · DejaVu Sans'), findsOneWidget);
    expect(find.text('Sülüs · Lugat Sülüs'), findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.byType(ButtonStyleButton)),
      findsNothing,
    );

    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    expect(dialog, findsNothing);
  });

  testWidgets('the notice starts with an info icon', (t) async {
    await t.pumpWidget(_header('قلم'));
    await t.tap(find.text('قلم'));
    await t.pumpAndSettle();
    final notice = find.text(OttomanScriptsDialog.notice);
    final icon = find.byIcon(Icons.info_outline);
    expect(notice, findsOneWidget);
    expect(icon, findsOneWidget);
    expect(t.getCenter(icon).dx, lessThan(t.getTopLeft(notice).dx));
    expect(
      t.getBottomLeft(notice).dy,
      lessThan(t.getTopLeft(find.text('Nesih · Amiri')).dy),
    );
  });

  testWidgets('long-pressing a sample sets the header font and closes', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('lugat_font');
    addTearDown(() => dir.deleteSync(recursive: true));
    final settings = (await t.runAsync(
      () => AppSettings.fromFile(File('${dir.path}/settings.json')),
    ))!;
    await t.pumpWidget(
      SettingsScope(notifier: settings, child: _header('قلم')),
    );
    TextStyle headerStyle() => t
        .widget<Text>(
          find.descendant(
            of: find.byType(EntryHeader),
            matching: find.text('قلم'),
          ),
        )
        .style!;
    expect(headerStyle().fontFamily, LugatFonts.ottoman);

    await t.tap(find.text('قلم'));
    await t.pumpAndSettle();
    final dialog = find.byType(OttomanScriptsDialog);
    await t.tap(find.descendant(of: dialog, matching: find.text('قلم')).at(2));
    await t.pumpAndSettle();
    expect(dialog, findsOneWidget);
    expect(settings.ottomanFont, isNull);

    await t.longPress(
      find.descendant(of: dialog, matching: find.text('قلم')).at(2),
    );
    await t.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(settings.ottomanFont, LugatFonts.ruqaaSample);
    expect(headerStyle().fontFamily, LugatFonts.ruqaaSample);
    expect(headerStyle().fontSize, LugatType.displayLg.fontSize);

    List<String?> shownFonts() => [
      for (final w in t.widgetList<Text>(
        find.descendant(of: dialog, matching: find.text('قلم')),
      ))
        w.style!.fontFamily,
    ];
    await t.tap(find.text('قلم'));
    await t.pumpAndSettle();
    expect(shownFonts(), [
      LugatFonts.ottoman,
      LugatFonts.naskhSample,
      LugatFonts.dejavuSample,
      LugatFonts.nastaliqSample,
      LugatFonts.thuluthSample,
    ]);
    expect(find.text('Nesih · Noto Naskh Arabic'), findsOneWidget);

    await t.longPress(
      find.descendant(of: dialog, matching: find.text('قلم')).first,
    );
    await t.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(settings.ottomanFont, isNull);
    expect(headerStyle().fontFamily, LugatFonts.ottoman);
    expect(headerStyle().height, LugatType.displayLg.height);

    await t.tap(find.text('قلم'));
    await t.pumpAndSettle();
    expect(shownFonts(), [
      LugatFonts.naskhSample,
      LugatFonts.dejavuSample,
      LugatFonts.ruqaaSample,
      LugatFonts.nastaliqSample,
      LugatFonts.thuluthSample,
    ]);
    final thuluth = find
        .descendant(of: dialog, matching: find.text('قلم'))
        .last;
    await t.ensureVisible(thuluth);
    await t.pumpAndSettle();
    await t.longPress(thuluth);
    await t.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(settings.ottomanFont, LugatFonts.thuluthSample);
    expect(headerStyle().fontFamily, LugatFonts.thuluthSample);

    settings.ottomanFont = 'NoSuchFont';
    await t.pump();
    expect(headerStyle().fontFamily, LugatFonts.ottoman);
  });

  testWidgets('a missing spelling is not tappable', (t) async {
    await t.pumpWidget(_header(missing));
    await t.tap(find.text(missing));
    await t.pumpAndSettle();
    expect(find.byType(OttomanScriptsDialog), findsNothing);
  });

  testWidgets('a wide spelling shrinks instead of wrapping', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const word = 'مستنطقلشمهمیورلرمش';
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showOttomanScriptsDialog(context, word),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();

    final dialog = t.getRect(find.byType(OttomanScriptsDialog));
    final content = dialog.width - 2 * LugatSpacing.gutterLg;
    final samples = find.descendant(
      of: find.byType(OttomanScriptsDialog),
      matching: find.text(word),
    );
    expect(samples, findsNWidgets(5));
    for (final e in samples.evaluate()) {
      final text = e.widget as Text;
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
      expect(text.style!.fontSize, OttomanScriptsDialog.sampleSize);
      final rect = t.getRect(find.byWidget(text));
      final unscaled = t
          .renderObject<RenderParagraph>(find.byWidget(text))
          .size
          .width;
      expect(rect.width, lessThanOrEqualTo(content + 0.01));
      expect(rect.width, lessThan(unscaled));
      expect(rect.height, lessThan(2 * OttomanScriptsDialog.sampleSize));
    }
  });

  testWidgets('long spellings fit a phone screen in every script', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final word in ['قلم', 'دولتِ عليّه', 'یالڭز', 'کتابخانه']) {
      await t.pumpWidget(
        MaterialApp(
          theme: lugatTheme(Brightness.light),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showOttomanScriptsDialog(context, word),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: word);
      final box = t.getRect(find.byType(OttomanScriptsDialog));
      expect(box.width, lessThanOrEqualTo(360), reason: word);
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
    }
  });
}
