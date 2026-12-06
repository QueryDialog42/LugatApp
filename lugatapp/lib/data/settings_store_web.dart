import 'dart:io';

import 'package:web/web.dart';

import 'settings.dart';

/// The browser's local storage; [dir] is ignored on the web.
Future<SettingsStore> defaultSettingsStore([Directory? dir]) async =>
    const LocalStorageSettingsStore();

/// A [SettingsStore] in the browser's local storage.
class LocalStorageSettingsStore implements SettingsStore {
  static const _key = 'lugat.settings';

  /// Creates the store.
  const LocalStorageSettingsStore();

  @override
  Future<String?> read() async => window.localStorage.getItem(_key);

  @override
  Future<void> write(String json) async =>
      window.localStorage.setItem(_key, json);
}
