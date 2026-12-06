import 'dart:io';

import 'package:flutter/services.dart';
import 'package:sqlite3/wasm.dart';
import 'package:typed_data/typed_buffers.dart';

const _dbAsset = 'assets/db/lugat.db';
const _dbPath = '/lugat.db';

/// Loads SQLite from the bundled `sqlite3.wasm` and opens the bundled DB
/// read-only from memory. [dir] is ignored on the web.
Future<CommonDatabase> openBundledDb([Directory? dir]) async {
  final sqlite = await WasmSqlite3.loadFromUrl(
    Uri.base.resolve('sqlite3.wasm'),
  );
  final data = await rootBundle.load(_dbAsset);
  final fs = InMemoryFileSystem();
  fs.fileData[_dbPath] = Uint8Buffer()
    ..addAll(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  sqlite.registerVirtualFileSystem(fs, makeDefault: true);
  return sqlite.open(_dbPath, mode: OpenMode.readOnly);
}
