import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/data/settings.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('lugat_settings'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('a missing file gives the system theme', () async {
    final s = await AppSettings.fromFile(File('${dir.path}/settings.json'));
    expect(s.themeMode, ThemeMode.system);
  });

  test('changes are saved, reported and survive a reload', () async {
    final file = File('${dir.path}/settings.json');
    final s = await AppSettings.fromFile(file);
    expect(s.ottomanFont, isNull);
    var notified = 0;
    s.addListener(() => notified++);
    s.themeMode = ThemeMode.light;
    s.themeMode = ThemeMode.dark;
    s.ottomanFont = 'ArefRuqaa';
    s.ottomanFont = 'ArefRuqaa';
    expect(notified, 3);
    await s.save();
    final reloaded = await AppSettings.fromFile(file);
    expect(reloaded.themeMode, ThemeMode.dark);
    expect(reloaded.ottomanFont, 'ArefRuqaa');
    expect(File('${file.path}.tmp').existsSync(), isFalse);
  });

  test('the file keeps the themeMode key Android reads', () async {
    final file = File('${dir.path}/settings.json');
    final s = await AppSettings.fromFile(file);
    s.themeMode = ThemeMode.dark;
    await s.save();
    expect(file.readAsStringSync(), contains('"themeMode":"dark"'));
  });

  test('a broken file falls back to the system theme', () async {
    final file = File('${dir.path}/settings.json')..writeAsStringSync('{');
    expect((await AppSettings.fromFile(file)).themeMode, ThemeMode.system);
    file.writeAsStringSync('{"themeMode": "purple"}');
    expect((await AppSettings.fromFile(file)).themeMode, ThemeMode.system);
  });
}
