import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'settings_store.dart';

/// Where [AppSettings] keeps its JSON.
abstract interface class SettingsStore {
  /// Returns the saved JSON, or null when nothing is saved.
  Future<String?> read();

  /// Replaces the saved JSON with [json].
  Future<void> write(String json);
}

/// A [SettingsStore] in a file, replaced in one step on every write.
class FileSettingsStore implements SettingsStore {
  /// The settings file.
  final File file;

  /// Creates a store in [file].
  const FileSettingsStore(this.file);

  @override
  Future<String?> read() async {
    try {
      return await file.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String json) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(json, flush: true);
    await tmp.rename(file.path);
  }
}

/// User settings kept as a small JSON document: a file in app storage on
/// native platforms, local storage on the web. Every change is saved and
/// reported to listeners. Android's MainActivity reads `themeMode` from the
/// same file to pick the splash theme.
class AppSettings extends ChangeNotifier {
  final SettingsStore _store;
  Future<void> _lastSave = Future.value();
  ThemeMode _themeMode;
  String? _ottomanFont;

  AppSettings._(this._store, this._themeMode, this._ottomanFont);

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
  static Future<AppSettings> fromFile(File file) =>
      fromStore(FileSettingsStore(file));

  /// Reads the settings from [store]; missing or unreadable values fall back
  /// to their defaults.
  static Future<AppSettings> fromStore(SettingsStore store) async {
    Object? json;
    try {
      final text = await store.read();
      json = text == null ? null : jsonDecode(text);
    } on FormatException {
      json = null;
    }
    final map = json is Map ? json : const {};
    final mode = ThemeMode.values.firstWhere(
      (m) => m.name == map['themeMode'],
      orElse: () => ThemeMode.system,
    );
    final font = map['ottomanFont'];
    return AppSettings._(store, mode, font is String ? font : null);
  }

  /// Reads the settings from the platform's default store; on native
  /// platforms a file in [dir] (default: the app support directory).
  static Future<AppSettings> load([Directory? dir]) async =>
      fromStore(await defaultSettingsStore(dir));

  /// Writes the settings, replacing the file in one step. Saves run one
  /// after another, each writing the values current when it starts.
  Future<void> save() => _lastSave = _lastSave.then((_) => _write());

  Future<void> _write() => _store.write(
    jsonEncode({
      'themeMode': _themeMode.name,
      if (_ottomanFont != null) 'ottomanFont': _ottomanFont,
    }),
  );
}
