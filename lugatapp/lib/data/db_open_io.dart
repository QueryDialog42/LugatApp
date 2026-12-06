import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

const _dbAsset = 'assets/db/lugat.db';
const _versionAsset = 'assets/db/lugat.db.version';

/// Copies the bundled DB to [dir] (default: the app support directory)
/// when missing or outdated, then opens it read-only.
Future<Database> openBundledDb([Directory? dir]) async {
  dir ??= await getApplicationSupportDirectory();
  final dbFile = File('${dir.path}/lugat.db');
  final versionFile = File('${dir.path}/lugat.db.version');
  final bundled = await rootBundle.loadString(_versionAsset);
  final current = await versionFile.exists()
      ? await versionFile.readAsString()
      : null;
  if (!await dbFile.exists() || current != bundled) {
    final data = await rootBundle.load(_dbAsset);
    final tmp = File('${dbFile.path}.tmp');
    await tmp.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
    await tmp.rename(dbFile.path);
    await versionFile.writeAsString(bundled, flush: true);
  }
  return sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
}
