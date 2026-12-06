import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lugatapp/data/dictionary.dart';
import 'package:lugatapp/data/settings.dart';
import 'package:lugatapp/main.dart';
import 'package:lugatapp/ui/debug_mode.dart';
import 'package:lugatapp/ui/search_screen.dart';
import 'package:lugatapp/ui/translate_screen.dart';

Finder get _output => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is DebugTag && w.name == 'TranslateOutput',
  ),
  matching: find.byType(RichText),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the Çeviri screen transliterates sentences both ways', (
    t,
  ) async {
    final dictionary = await SqliteDictionary.open();
    await t.pumpWidget(
      LugatApp(
        settings: await AppSettings.load(),
        dictionary: Future.value(dictionary),
      ),
    );
    await t.pumpAndSettle();

    await t.tap(find.byTooltip(SearchScreen.translateTooltip));
    await t.pumpAndSettle();
    expect(find.byType(TranslateScreen), findsOneWidget);

    await t.enterText(find.byType(TextField), 'Kitabı buraya bırakmıştım.');
    await t.pumpAndSettle(const Duration(milliseconds: 400));
    final ottoman = t.widget<RichText>(_output);
    expect(ottoman.text.toPlainText(), 'کتابی بورایه براقمشدم.');
    expect(ottoman.textDirection, TextDirection.rtl);

    await t.enterText(find.byType(TextField), 'كتابى بورایه براقمشدم.');
    await t.pumpAndSettle(const Duration(milliseconds: 400));
    final latin = t.widget<RichText>(_output);
    expect(latin.text.toPlainText(), startsWith('kitâbı '));
    expect(latin.text.toPlainText(), endsWith(' bırakmıştım.'));
    expect(find.text(TranslateScreen.ambiguousNote), findsOneWidget);

    TextSpan? underlined;
    latin.text.visitChildren((s) {
      if (s is TextSpan && s.text == 'kitâbı' && s.recognizer != null) {
        underlined = s;
        return false;
      }
      return true;
    });
    (underlined!.recognizer! as dynamic).onTap();
    await t.pumpAndSettle();
    expect(find.text(TranslateScreen.optionsTitle), findsOneWidget);
    await t.tap(find.text('Kitâbî'));
    await t.pumpAndSettle();
    expect(
      t.widget<RichText>(_output).text.toPlainText(),
      startsWith('Kitâbî '),
    );
  });
}
