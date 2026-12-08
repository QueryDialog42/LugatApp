import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lugatapp/data/dictionary.dart';
import 'package:lugatapp/data/settings.dart';
import 'package:lugatapp/main.dart';
import 'package:lugatapp/ui/components/ottoman_scripts_dialog.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the chosen Ottoman font survives a restart', (t) async {
    final settings = await AppSettings.load();
    final previous = settings.ottomanFont;
    addTearDown(() async {
      final restore = await AppSettings.load();
      restore.ottomanFont = previous;
      await restore.save();
    });
    settings.ottomanFont = null;
    await settings.save();
    final dictionary = await openSqliteDictionary();
    await t.pumpWidget(
      LugatApp(settings: settings, dictionary: Future.value(dictionary)),
    );
    await t.pump();
    await t.enterText(find.byType(TextField), 'kalem');
    await t.pumpAndSettle();
    await t.tap(find.text('قلم').first);
    await t.pumpAndSettle();
    final dialog = find.byType(OttomanScriptsDialog);
    await t.longPress(
      find.descendant(of: dialog, matching: find.text('قلم')).at(2),
    );
    await t.pumpAndSettle();
    expect(settings.ottomanFont, 'ArefRuqaa');
    await settings.save();
    expect((await AppSettings.load()).ottomanFont, 'ArefRuqaa');
  });
}
