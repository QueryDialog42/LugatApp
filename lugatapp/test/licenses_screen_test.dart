import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/data/settings.dart';
import 'package:lugatapp/ui/debug_mode.dart';
import 'package:lugatapp/ui/licenses_screen.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';
import 'package:lugatapp/ui/settings_scope.dart';

void main() {
  testWidgets('the switch below the licenses turns debug mode on and off', (
    t,
  ) async {
    final debug = ValueNotifier(false);
    addTearDown(debug.dispose);
    await t.pumpWidget(
      DebugMode(
        notifier: debug,
        child: MaterialApp(
          theme: lugatTheme(Brightness.dark),
          home: const LicensesScreen(),
        ),
      ),
    );
    final label = find.text(LicensesScreen.debugModeLabel);
    expect(label, findsOneWidget);
    expect(find.byType(LicensePage), findsOneWidget);
    expect(
      t.getTopLeft(label).dy,
      greaterThanOrEqualTo(t.getBottomLeft(find.byType(LicensePage)).dy),
    );

    await t.tap(label);
    await t.pump();
    expect(debug.value, isTrue);
    expect(
      t
          .widget<SwitchListTile>(
            find.ancestor(of: label, matching: find.byType(SwitchListTile)),
          )
          .value,
      isTrue,
    );

    await t.tap(label);
    await t.pump();
    expect(debug.value, isFalse);
  });

  testWidgets('the dark mode switch under debug mode switches the theme', (
    t,
  ) async {
    final debug = ValueNotifier(false);
    addTearDown(debug.dispose);
    final dir = Directory.systemTemp.createTempSync('lugat_licenses');
    addTearDown(() => dir.deleteSync(recursive: true));
    final settings = (await t.runAsync(
      () => AppSettings.fromFile(File('${dir.path}/settings.json')),
    ))!;
    t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await t.pumpWidget(
      DebugMode(
        notifier: debug,
        child: SettingsScope(
          notifier: settings,
          child: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => MaterialApp(
              theme: lugatTheme(Brightness.light),
              darkTheme: lugatTheme(Brightness.dark),
              themeMode: settings.themeMode,
              home: const LicensesScreen(),
            ),
          ),
        ),
      ),
    );
    final label = find.text(LicensesScreen.darkModeLabel);
    expect(
      t.getTopLeft(label).dy,
      greaterThan(t.getTopLeft(find.text(LicensesScreen.debugModeLabel)).dy),
    );
    SwitchListTile tile() => t.widget<SwitchListTile>(
      find.ancestor(of: label, matching: find.byType(SwitchListTile)),
    );
    Brightness brightness() =>
        Theme.of(t.element(find.byType(LicensesScreen))).brightness;
    expect(tile().value, isFalse);
    expect(brightness(), Brightness.light);

    await t.tap(label);
    await t.pumpAndSettle();
    expect(settings.themeMode, ThemeMode.dark);
    expect(brightness(), Brightness.dark);
    expect(tile().value, isTrue);

    await t.tap(label);
    await t.pumpAndSettle();
    expect(settings.themeMode, ThemeMode.light);
    expect(brightness(), Brightness.light);
  });
}
