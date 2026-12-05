import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// User settings kept in a small JSON file in app storage. Every change is
/// saved and reported to listeners. Android's MainActivity reads `themeMode`
/// from the same file to pick the splash theme.
class AppSettings extends ChangeNotifier {
  final File _file;
  Future<void> _lastSave = Future.value();
  ThemeMode _themeMode;
  String? _ottomanFont;

  AppSettings._(this._file, this._themeMode, this._ottomanFont);

  /// The chosen theme mode; [ThemeMode.system] until the user picks one.
  ThemeMode get themeMode => _themeMode;

  set themeMode(ThemeMode value) {
    if (value == _themeMode) return;
    _themeMode = value;
    _changed();
  }

  /// Font family of the entry header's Ottoman spelling; null for the
  /// default.
  String? get ottomanFont => _ottomanFont;

  set ottomanFont(String? value) {
    if (value == _ottomanFont) return;
    _ottomanFont = value;
    _changed();
  }

  void _changed() {
    notifyListeners();
    unawaited(save());
  }

  /// Reads the settings from [file]; missing or unreadable values fall back
  /// to their defaults.
  static Future<AppSettings> fromFile(File file) async {
    Object? json;
    try {
      json = jsonDecode(await file.readAsString());
    } on FileSystemException {
      json = null;
    } on FormatException {
      json = null;
    }
    final map = json is Map ? json : const {};
    final mode = ThemeMode.values.firstWhere(
      (m) => m.name == map['themeMode'],
      orElse: () => ThemeMode.system,
    );
    final font = map['ottomanFont'];
    return AppSettings._(file, mode, font is String ? font : null);
  }

  /// Reads the settings from [dir] (default: the app support directory).
  static Future<AppSettings> load([Directory? dir]) async {
    dir ??= await getApplicationSupportDirectory();
    return fromFile(File('${dir.path}/settings.json'));
  }

  /// Writes the settings, replacing the file in one step. Saves run one
  /// after another, each writing the values current when it starts.
  Future<void> save() => _lastSave = _lastSave.then((_) => _write());

  Future<void> _write() async {
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'themeMode': _themeMode.name,
        if (_ottomanFont != null) 'ottomanFont': _ottomanFont,
      }),
      flush: true,
    );
    await tmp.rename(_file.path);
  }
}
