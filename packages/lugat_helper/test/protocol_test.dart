import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:lugat_core/dictionary_view.dart';
import 'package:lugat_helper/lugat_helper.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

const _dbPath = '../../data/build/lugat.db';

void main() {
  final skip =
      File(_dbPath).existsSync() ? false : 'real DB missing at $_dbPath';

  group('real DB', skip: skip, () {
    late SqliteDictionary dictionary;
    late HelperProtocol protocol;

    setUpAll(() {
      dictionary = SqliteDictionary(
        sqlite3.open(_dbPath, mode: OpenMode.readOnly),
      );
      protocol = HelperProtocol(dictionary);
    });

    tearDownAll(() => dictionary.close());

    Map<String, Object?> header(Map<String, Object?> answer) =>
        answer['header']! as Map<String, Object?>;

    List<Map<String, Object?>> rest(Map<String, Object?> answer) => [
          for (final r in answer['rest']! as List)
            for (final e in r as List) e as Map<String, Object?>,
        ];

    test('a text over the limit throws, at the limit it is answered', () {
      for (final (answer, max) in [
        (protocol.search, HelperProtocol.maxQueryLength),
        (protocol.translate, HelperProtocol.maxSentenceLength),
      ]) {
        expect(
          () => answer('a' * (max + 1)),
          throwsA(isA<FormatException>().having((e) => e.message, 'message',
              'Metin çok uzun (en fazla $max karakter)')),
        );
        expect(answer(' ${'a' * max} '), isNotEmpty);
      }
    });

    test('kalem heads with its Ottoman spelling', () {
      final answer = protocol.search('kalem');
      expect(answer['state'], 'found');
      expect(header(answer)['latin'], 'kalem');
      expect(header(answer)['ottoman'], 'قلم');
    });

    test('klm heads with kalem and lists kelam and kilim below', () {
      final answer = protocol.search('klm');
      expect(header(answer)['latin'], 'kalem');
      expect(
        [for (final e in rest(answer)) e['latin']],
        containsAll(['kelam', 'kilim']),
      );
    });

    test('Arabic-script قلم heads with kalem', () {
      final answer = protocol.search('قلم');
      expect(header(answer)['ottoman'], 'قلم');
      expect(header(answer)['latin'], 'kalem');
    });

    test('other results carry display-ready lines and a search term', () {
      final answer = protocol.search('klm');
      final kelam = rest(answer).firstWhere((e) => e['latin'] == 'kelam');
      expect(kelam['term'], 'kelam');
      expect(kelam['meta'], contains(' • '));
      for (final s in kelam['senses']! as List) {
        expect(s, matches(RegExp(r'^\d+\. ')));
      }
    });

    test('an unknown word is not found', () {
      final answer = protocol.search('xqzwv');
      expect(answer['state'], 'notFound');
      expect(header(answer)['meta'], EntryHeaderData.notFoundMeta);
    });

    test('an empty query is empty', () {
      final answer = protocol.search('  ');
      expect(answer['state'], 'empty');
      expect(answer['header'], isNull);
    });

    test('a Latin sentence is written in Ottoman', () {
      final answer = protocol.translate('kalem ve kâğıt');
      expect(answer['toOttoman'], isTrue);
      final words = [
        for (final w in answer['words']! as List)
          if ((w as Map)['isWord'] == true) w,
      ];
      expect(words.first['source'], 'kalem');
      expect(words.first['options'], contains('قلم'));
    });

    test('an Arabic-script word is written in Latin', () {
      final answer = protocol.translate('قلم');
      expect(answer['toOttoman'], isFalse);
      final word = (answer['words']! as List).first as Map;
      expect(word['options'], contains('kalem'));
    });

    group('on a private bus', () {
      late Process bus;
      late Process service;
      late DBusClient client;

      setUpAll(() async {
        bus = await Process.start(
            'dbus-daemon', ['--session', '--nofork', '--print-address']);
        final address = await bus.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first;
        client = DBusClient(DBusAddress(address));
        final owned = client.nameOwnerChanged
            .firstWhere((e) => e.name == LugatService.busName);
        await client.ping();
        service = await Process.start(
          Platform.resolvedExecutable,
          ['run', 'bin/lugat_helper.dart', '--db', _dbPath],
          environment: {'DBUS_SESSION_BUS_ADDRESS': address},
        );
        await owned;
      });

      tearDownAll(() async {
        await client.close();
        service.kill();
        bus.kill();
      });

      Future<DBusMethodSuccessResponse> call(
              String method, List<DBusValue> values) =>
          client.callMethod(
            destination: LugatService.busName,
            path: DBusObjectPath(LugatService.objectPath),
            interface: LugatService.busName,
            name: method,
            values: values,
            replySignature: DBusSignature('s'),
          );

      Future<Map<String, Object?>> json(String method, String text) async {
        final reply = await call(method, [DBusString(text)]);
        return jsonDecode(reply.returnValues.single.asString())
            as Map<String, Object?>;
      }

      test('Search and Translate answer JSON', () async {
        expect(header(await json('Search', 'kalem'))['ottoman'], 'قلم');
        expect((await json('Translate', 'kalem'))['toOttoman'], isTrue);
      });

      test('a text over the limit is an InvalidArgs error', () {
        expect(
          call('Search', [DBusString('a' * 101)]),
          throwsA(isA<DBusInvalidArgsException>().having((e) => e.message,
              'message', 'Metin çok uzun (en fazla 100 karakter)')),
        );
      });

      test('wrong arguments and unknown methods are errors', () {
        expect(call('Search', [DBusUint32(1)]),
            throwsA(isA<DBusInvalidArgsException>()));
        expect(call('Nope', [DBusString('')]),
            throwsA(isA<DBusUnknownMethodException>()));
      });
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
