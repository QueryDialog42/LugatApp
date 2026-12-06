import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/ui/components/search_bar.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';
import 'package:lugatapp/ui/theme/tokens.dart';

import 'support/fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  late List<String> changed;
  late List<String> submitted;

  Future<void> pumpBar(WidgetTester t, Brightness b) async {
    changed = [];
    submitted = [];
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(b),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: LugatSearchBar(
                onChanged: changed.add,
                onSubmitted: submitted.add,
              ),
            ),
          ),
        ),
      ),
    );
  }

  BoxDecoration decoration(WidgetTester t) {
    final box = t.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    return box.decoration! as BoxDecoration;
  }

  testWidgets('shows the placeholder, centered, until text is typed', (
    t,
  ) async {
    await pumpBar(t, Brightness.dark);
    final hint = find.text(LugatSearchBar.placeholder);
    expect(hint, findsOneWidget);
    expect(
      t.getCenter(hint).dx,
      closeTo(t.getCenter(find.byType(TextField)).dx, 0.5),
    );
    expect(
      t.widget<TextField>(find.byType(TextField)).textAlign,
      TextAlign.center,
    );
    double opacity() => t
        .widget<AnimatedOpacity>(
          find.ancestor(of: hint, matching: find.byType(AnimatedOpacity)).first,
        )
        .opacity;
    expect(opacity(), 1);
    await t.enterText(find.byType(TextField), 'klm');
    await t.pumpAndSettle();
    expect(opacity(), 0);
  });

  testWidgets('is 60 px tall like the HTML form, with real fonts', (t) async {
    await pumpBar(t, Brightness.dark);
    expect(t.getSize(find.byType(LugatSearchBar)).height, 60);
    for (final text in ['klm', 'قلمدن', 'kalem قلم']) {
      await t.enterText(find.byType(TextField), text);
      await t.pump();
      expect(t.getSize(find.byType(LugatSearchBar)).height, 60, reason: text);
    }
  });

  for (final b in Brightness.values) {
    testWidgets('border turns accent while focused ($b)', (t) async {
      await pumpBar(t, b);
      final c = b == Brightness.dark ? LugatColors.dark : LugatColors.light;
      expect(decoration(t).color, c.surfaceContainerHigh);
      expect((decoration(t).border! as Border).top.color, c.outlineVariant);
      await t.tap(find.byType(TextField));
      await t.pumpAndSettle();
      expect((decoration(t).border! as Border).top.color, c.accent);
    });
  }

  testWidgets('reports edits and submits from keyboard and button', (t) async {
    await pumpBar(t, Brightness.dark);
    await t.enterText(find.byType(TextField), 'klm');
    expect(changed.last, 'klm');
    await t.testTextInput.receiveAction(TextInputAction.search);
    expect(submitted, ['klm']);
    await t.tap(find.bySemanticsLabel(LugatSearchBar.buttonLabel));
    expect(submitted, ['klm', 'klm']);
  });

  testWidgets('Arabic input is right-to-left', (t) async {
    await pumpBar(t, Brightness.dark);
    await t.enterText(find.byType(TextField), 'قلم');
    await t.pump();
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.textDirection, TextDirection.rtl);
  });

  testWidgets('accepts at most maxLength characters', (t) async {
    await pumpBar(t, Brightness.dark);
    final max = LugatSearchBar.maxLength;
    await t.enterText(find.byType(TextField), 'a' * (max + 20));
    await t.pump();
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'a' * max);
    expect(changed.last, 'a' * max);
    expect(find.textContaining('/$max'), findsNothing);
  });
}
