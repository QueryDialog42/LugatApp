import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:lugatapp/data/settings.dart';
import 'package:lugatapp/ui/debug_mode.dart';
import 'package:lugatapp/ui/licenses_screen.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';
import 'package:lugatapp/ui/theme/tokens.dart';
import 'package:lugatapp/ui/settings_scope.dart';

void main() {
  PackageInfo.setMockInitialValues(
    appName: 'Lügât',
    packageName: 'com.gencoproducts.lugatapp',
    version: '0.1.0',
    buildNumber: '1',
    buildSignature: '',
  );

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
    expect(
      t.getTopLeft(label).dy,
      greaterThan(t.getBottomLeft(find.text(LicensesScreen.siteLabel)).dy),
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

  for (final brightness in Brightness.values) {
    testWidgets(
      'the application name is drawn like the app bar title ($brightness)',
      (t) async {
        await t.pumpWidget(
          MaterialApp(
            theme: lugatTheme(brightness),
            home: const LicensesScreen(),
          ),
        );
        await t.pumpAndSettle();
        final name = t.widget<Text>(find.text(LicensesScreen.applicationName));
        final colors = brightness == Brightness.dark
            ? LugatColors.dark
            : LugatColors.light;
        expect(name.style!.color, colors.primary);
        expect(name.style!.fontWeight, FontWeight.w700);
      },
    );
  }

  testWidgets('the version is shown under the application name', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.light),
        home: const LicensesScreen(),
      ),
    );
    await t.pumpAndSettle();
    final version = find.text('Sürüm 0.1.0 (1)');
    expect(version, findsOneWidget);
    expect(
      t.getTopLeft(version).dy,
      greaterThan(t.getTopLeft(find.text(LicensesScreen.applicationName)).dy),
    );
  });

  testWidgets('no license list is shown; the site link opens the website', (
    t,
  ) async {
    final opened = <Uri>[];
    await t.pumpWidget(
      MaterialApp(
        theme: lugatTheme(Brightness.light),
        home: LicensesScreen(
          openUrl: (url) async {
            opened.add(url);
            return true;
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(LicensePage), findsNothing);
    final powered = find.text(LicensesScreen.poweredByFlutter);
    final link = find.text(LicensesScreen.siteLabel);
    expect(powered, findsOneWidget);
    expect(link, findsOneWidget);
    expect(
      t.getTopLeft(powered).dy,
      greaterThan(t.getTopLeft(find.text('Sürüm 0.1.0 (1)')).dy),
    );
    expect(t.getTopLeft(link).dy, greaterThan(t.getBottomLeft(powered).dy));

    await t.tap(link);
    await t.pump();
    expect(opened, [Uri.parse('https://lugathome.pages.dev')]);
  });

  test('the version label omits an empty build number', () {
    PackageInfo info(String build) => PackageInfo(
      appName: '',
      packageName: '',
      version: '0.1.0',
      buildNumber: build,
    );
    expect(LicensesScreen.versionLabel(info('1')), 'Sürüm 0.1.0 (1)');
    expect(LicensesScreen.versionLabel(info('')), 'Sürüm 0.1.0');
  });
}
