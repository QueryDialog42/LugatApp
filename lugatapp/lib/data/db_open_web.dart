import 'dart:io';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/services.dart';
import 'package:sqlite3/wasm.dart';
import 'package:typed_data/typed_buffers.dart';
import 'package:web/web.dart' as web;

const _dbAsset = 'assets/db/lugat.db';
const _dbPath = '/lugat.db';

/// The gzip copy that `tools/build_common.py` puts in place of [_dbAsset] in
/// the site and extension builds.
const _gzipAsset = '$_dbAsset.gz';

/// Loads SQLite from the bundled `sqlite3.wasm` and opens the bundled DB
/// read-only from memory, fetching both at the same time. [dir] is ignored
/// on the web.
Future<CommonDatabase> openBundledDb([Directory? dir]) async {
  final (sqlite, bytes) = await (
    WasmSqlite3.loadFromUrl(Uri.base.resolve('sqlite3.wasm')),
    _loadDb(),
  ).wait;
  final fs = InMemoryFileSystem();
  fs.fileData[_dbPath] = Uint8Buffer()..addAll(bytes);
  sqlite.registerVirtualFileSystem(fs, makeDefault: true);
  return sqlite.open(_dbPath, mode: OpenMode.readOnly);
}

/// The DB bytes: [_gzipAsset] decompressed with the browser's
/// `DecompressionStream`, or [_dbAsset] when there is no gzip copy (debug
/// builds).
Future<Uint8List> _loadDb() async {
  final url = ui_web.assetManager.getAssetUrl(_gzipAsset);
  final response = await web.window.fetch(url.toJS).toDart;
  if (!response.ok) {
    final data = await rootBundle.load(_dbAsset);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
  final packed = (await response.arrayBuffer().toDart).toDart.asUint8List();
  if (packed.length < 2 || packed[0] != 0x1f || packed[1] != 0x8b) {
    return packed;
  }
  final gunzip = web.DecompressionStream('gzip');
  final plain = web.Response(packed.toJS).body!.pipeThrough(
    web.ReadableWritablePair(
      readable: gunzip.readable,
      writable: gunzip.writable,
    ),
  );
  return (await web.Response(plain).arrayBuffer().toDart).toDart
      .asUint8List();
}
