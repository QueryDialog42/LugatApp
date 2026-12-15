import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:lugat_core/dictionary_view.dart';
import 'package:lugat_helper/lugat_helper.dart';
import 'package:sqlite3/sqlite3.dart';

const _idleLimit = Duration(seconds: 60);
const _drainTime = Duration(milliseconds: 500);

/// Serves the dictionary on the session bus as [LugatService] and exits when
/// it was not called for a minute. The bus starts it again on the next call.
///
/// Usage: `lugat_helper --db <path to lugat.db> [--check]`. With `--check` it
/// only searches one word without using the bus, and exits with 0 if it was
/// found, or else 1.
Future<void> main(List<String> args) async {
  final at = args.indexOf('--db');
  final dbPath = at >= 0 && at + 1 < args.length ? args[at + 1] : null;
  if (dbPath == null || !File(dbPath).existsSync()) {
    stderr.writeln('usage: lugat_helper --db <path to lugat.db> [--check]');
    exit(64);
  }
  final protocol = HelperProtocol(
    SqliteDictionary(sqlite3.open(dbPath, mode: OpenMode.readOnly)),
  );
  if (args.contains('--check')) {
    exit(protocol.search('kalem')['state'] == 'found' ? 0 : 1);
  }
  await _serve(protocol);
  exit(0);
}

/// Returns when the service was idle for [_idleLimit]. The name is released
/// first, so a call made from then on starts a new process, and calls that
/// had already arrived are still answered during [_drainTime]. Nothing is left
/// to do if the bus is gone, as after a logout.
Future<void> _serve(HelperProtocol protocol) async {
  final client = DBusClient.session();
  final idle = Completer<void>();
  Timer startTimer() => Timer(_idleLimit, idle.complete);
  var timer = startTimer();
  await client.registerObject(LugatService(protocol, onCall: () {
    if (idle.isCompleted) return;
    timer.cancel();
    timer = startTimer();
  }));
  final reply = await client.requestName(
    LugatService.busName,
    flags: {DBusRequestNameFlag.doNotQueue},
  );
  if (reply != DBusRequestNameReply.primaryOwner) {
    stderr.writeln('${LugatService.busName} is already running');
    exit(1);
  }
  await idle.future;
  try {
    await client.releaseName(LugatService.busName);
  } on DBusClosedException {
    return;
  }
  await Future<void>.delayed(_drainTime);
  await client.close();
}
