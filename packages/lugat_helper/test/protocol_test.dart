import 'dart:convert';
import 'dart:io';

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

    test('a text over the limit gets an error, at the limit an answer', () {
      for (final (op, key, max) in [
        ('search', 'q', HelperProtocol.maxQueryLength),
        ('translate', 'text', HelperProtocol.maxSentenceLength),
      ]) {
        final long = protocol.handle({'id': 7, 'op': op, key: 'a' * (max + 1)});
        expect(long, {
          'id': 7,
          'error': 'Metin çok uzun (en fazla $max karakter)',
        });
        final full =
            protocol.handle({'id': 8, 'op': op, key: ' ${'a' * max} '});
        expect(full.containsKey('error'), isFalse, reason: op);
      }
    });

    test('kalem heads with its Ottoman spelling', () {
      final answer = protocol.handle({'id': 1, 'op': 'search', 'q': 'kalem'});
      expect(answer['id'], 1);
      expect(answer['state'], 'found');
      expect(header(answer)['latin'], 'kalem');
      expect(header(answer)['ottoman'], 'قلم');
    });

    test('klm heads with kalem and lists kelam and kilim below', () {
      final answer = protocol.handle({'id': 2, 'op': 'search', 'q': 'klm'});
      expect(header(answer)['latin'], 'kalem');
      expect(
        [for (final e in rest(answer)) e['latin']],
        containsAll(['kelam', 'kilim']),
      );
    });

    test('Arabic-script قلم heads with kalem', () {
      final answer = protocol.handle({'id': 3, 'op': 'search', 'q': 'قلم'});
      expect(header(answer)['ottoman'], 'قلم');
      expect(header(answer)['latin'], 'kalem');
    });

    test('other results carry display-ready lines and a search term', () {
      final answer = protocol.handle({'id': 4, 'op': 'search', 'q': 'klm'});
      final kelam = rest(answer).firstWhere((e) => e['latin'] == 'kelam');
      expect(kelam['term'], 'kelam');
      expect(kelam['meta'], contains(' • '));
      for (final s in kelam['senses']! as List) {
        expect(s, matches(RegExp(r'^\d+\. ')));
      }
    });

    test('an unknown word is not found', () {
      final answer = protocol.handle({'id': 5, 'op': 'search', 'q': 'xqzwv'});
      expect(answer['state'], 'notFound');
      expect(header(answer)['meta'], EntryHeaderData.notFoundMeta);
    });

    test('an empty query is empty', () {
      final answer = protocol.handle({'id': 6, 'op': 'search', 'q': '  '});
      expect(answer['state'], 'empty');
      expect(answer['header'], isNull);
    });

    test('a Latin sentence is written in Ottoman', () {
      final answer = protocol.handle({
        'id': 7,
        'op': 'translate',
        'text': 'kalem ve kâğıt',
      });
      expect(answer['toOttoman'], isTrue);
      final words = [
        for (final w in answer['words']! as List)
          if ((w as Map)['isWord'] == true) w,
      ];
      expect(words.first['source'], 'kalem');
      expect(words.first['options'], contains('قلم'));
    });

    test('an Arabic-script word is written in Latin', () {
      final answer =
          protocol.handle({'id': 8, 'op': 'translate', 'text': 'قلم'});
      expect(answer['toOttoman'], isFalse);
      final word = (answer['words']! as List).first as Map;
      expect(word['options'], contains('kalem'));
    });

    test('the bundled executable answers JSON lines', () async {
      final process = await Process.start(Platform.resolvedExecutable, [
        'run',
        'bin/lugat_helper.dart',
        '--db',
        _dbPath,
      ]);
      final lines = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .asBroadcastStream();
      expect(jsonDecode(await lines.first), {'ready': true});
      process.stdin.writeln('not json');
      process.stdin
          .writeln(jsonEncode({'id': 9, 'op': 'search', 'q': 'kalem'}));
      process.stdin.writeln(jsonEncode({'id': 10, 'op': 'nope'}));
      process.stdin.writeln('[1, 2]');
      final answers = await lines.take(4).map(jsonDecode).toList();
      await process.stdin.close();
      expect(await process.exitCode, 0);
      expect((answers[0] as Map)['error'], startsWith('bad JSON'));
      expect((answers[1] as Map)['id'], 9);
      expect(((answers[1] as Map)['header'] as Map)['ottoman'], 'قلم');
      expect(answers[2], {'id': 10, 'error': 'unknown op: nope'});
      expect(answers[3], {'id': null, 'error': 'request is not an object'});
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
