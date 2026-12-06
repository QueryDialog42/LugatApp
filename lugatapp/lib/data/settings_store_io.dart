import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'settings.dart';

/// The settings file `settings.json` in [dir] (default: the app support
/// directory).
Future<SettingsStore> defaultSettingsStore([Directory? dir]) async {
  dir ??= await getApplicationSupportDirectory();
  return FileSettingsStore(File('${dir.path}/settings.json'));
}
