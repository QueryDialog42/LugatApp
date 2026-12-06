import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lugatapp/data/dictionary.dart';
import 'package:lugatapp/data/settings.dart';
import 'package:lugatapp/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the bundled DB opens and searches end to end', (t) async {
    final dictionary = await SqliteDictionary.open();
    await t.pumpWidget(
      LugatApp(
        settings: await AppSettings.load(),
        dictionary: Future.value(dictionary),
      ),
    );
    await t.pump();
    expect(find.textContaining('Sözlük açılamadı'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);

    await t.enterText(find.byType(TextField), 'klm');
    await t.pumpAndSettle();
    expect(find.text('kalem'), findsWidgets);
    expect(find.text('قلم'), findsWidgets);

    await t.enterText(find.byType(TextField), 'kitabı');
    await t.pumpAndSettle();
    expect(find.text('kitâb'), findsWidgets);

    await t.enterText(find.byType(TextField), 'قلمدن');
    await t.pumpAndSettle();
    expect(find.text('kalem'), findsWidgets);
  });
}
