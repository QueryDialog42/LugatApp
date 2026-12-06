import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/data/update_check.dart';

void main() {
  group('isNewer', () {
    const cases = <(String, String, bool)>[
      ('v0.1.2', '0.1.1', true),
      ('v0.1.1', '0.1.1', false),
      ('v0.1.0', '0.1.1', false),
      ('v0.1.10', '0.1.9', true),
      ('v1.0.0', '0.9.9', true),
      ('0.2.0', '0.1.9', true),
      ('v0.1.1.1', '0.1.1', true),
      ('v0.1', '0.1.0', false),
      ('v0.1.2+5', '0.1.2', false),
      ('v0.1.2-beta', '0.1.1', false),
      ('latest', '0.1.1', false),
      ('', '0.1.1', false),
      ('v0.1.2', 'abc', false),
    ];
    for (final (latest, current, expected) in cases) {
      test('$latest vs $current → $expected', () {
        expect(UpdateCheck.isNewer(latest, current), expected);
      });
    }
  });

  group('fetchLatestTag', () {
    late HttpServer server;
    late Uri url;
    late void Function(HttpRequest) handle;
    final requests = <HttpRequest>[];

    setUp(() async {
      requests.clear();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      url = Uri.parse('http://127.0.0.1:${server.port}/latest');
      server.listen((request) {
        requests.add(request);
        handle(request);
      });
    });

    tearDown(() => server.close(force: true));

    void respond(int status, String body) {
      handle = (request) => request.response
        ..statusCode = status
        ..write(body)
        ..close();
    }

    test('returns tag_name and sends the GitHub headers', () async {
      respond(200, '{"tag_name": "v0.1.2", "name": "Lügât 0.1.2"}');
      expect(await UpdateCheck.fetchLatestTag(url: url), 'v0.1.2');
      final headers = requests.single.headers;
      expect(headers.value(HttpHeaders.userAgentHeader), 'Lugat');
      expect(
        headers.value(HttpHeaders.acceptHeader),
        'application/vnd.github+json',
      );
    });

    test('is null for a non-200 answer', () async {
      respond(404, '{"message": "Not Found"}');
      expect(await UpdateCheck.fetchLatestTag(url: url), isNull);
    });

    test('is null for malformed JSON', () async {
      respond(200, '<html>');
      expect(await UpdateCheck.fetchLatestTag(url: url), isNull);
    });

    test('is null when tag_name is missing or not a string', () async {
      respond(200, '{"tag_name": 3}');
      expect(await UpdateCheck.fetchLatestTag(url: url), isNull);
      respond(200, '[]');
      expect(await UpdateCheck.fetchLatestTag(url: url), isNull);
    });

    test('is null when the server does not answer in time', () async {
      handle = (_) {};
      final tag = await UpdateCheck.fetchLatestTag(
        url: url,
        timeout: const Duration(milliseconds: 200),
      );
      expect(tag, isNull);
    });

    test('is null when nothing listens', () async {
      await server.close(force: true);
      expect(await UpdateCheck.fetchLatestTag(url: url), isNull);
    });
  });

  test('downloadUrl is the stable latest-release APK link', () {
    expect(
      UpdateCheck.downloadUrl.toString(),
      'https://github.com/QueryDialog42/LugatApp/releases/latest/download/lugat.apk',
    );
  });
}
