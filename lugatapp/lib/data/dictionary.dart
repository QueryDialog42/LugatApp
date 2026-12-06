import 'dart:io';

import 'package:lugat_core/dictionary_view.dart';

import 'db_open.dart';

export 'package:lugat_core/dictionary_view.dart';

/// Opens the bundled DB read-only as a [SqliteDictionary]. On native
/// platforms it is first copied to [dir] (default: the app support
/// directory) when missing or outdated; on the web it is loaded into memory.
Future<SqliteDictionary> openSqliteDictionary([Directory? dir]) async =>
    SqliteDictionary(await openBundledDb(dir));
