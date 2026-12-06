import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';

/// Asks GitHub whether a newer release of the app has been published.
abstract final class UpdateCheck {
  /// The GitHub API endpoint describing the latest published release.
  static final Uri apiUrl = Uri.parse(
    'https://api.github.com/repos/QueryDialog42/LugatApp/releases/latest',
  );

  /// Always downloads the APK of the latest published release.
  static final Uri downloadUrl = Uri.parse(
    'https://github.com/QueryDialog42/LugatApp/releases/latest/download/lugat.apk',
  );

  /// How long [fetchLatestTag] waits for GitHub by default.
  static const Duration defaultTimeout = Duration(seconds: 5);

  /// Whether the release tag [latestTag] (e.g. `v0.1.2`) names a higher
  /// version than [current] (e.g. `0.1.1`). Versions are compared number by
  /// number, so `0.1.10` is newer than `0.1.9`; a malformed version is never
  /// newer.
  static bool isNewer(String latestTag, String current) {
    final latest = _parse(latestTag);
    final installed = _parse(current);
    if (latest == null || installed == null) return false;
    final length = latest.length > installed.length
        ? latest.length
        : installed.length;
    for (var i = 0; i < length; i++) {
      final a = i < latest.length ? latest[i] : 0;
      final b = i < installed.length ? installed[i] : 0;
      if (a != b) return a > b;
    }
    return false;
  }

  static List<int>? _parse(String version) {
    var text = version.trim();
    if (text.startsWith('v') || text.startsWith('V')) text = text.substring(1);
    text = text.split('+').first;
    if (text.isEmpty) return null;
    final parts = <int>[];
    for (final part in text.split('.')) {
      final number = int.tryParse(part);
      if (number == null || number < 0) return null;
      parts.add(number);
    }
    return parts;
  }

  /// The `tag_name` of the latest release at [url] (default [apiUrl]), or
  /// null when the request fails, times out after [timeout], or the answer
  /// is not a release.
  static Future<String?> fetchLatestTag({
    Uri? url,
    Duration timeout = defaultTimeout,
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      return await _fetch(client, url ?? apiUrl).timeout(timeout);
    } on Object {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<String?> _fetch(HttpClient client, Uri url) async {
    final request = await client.getUrl(url);
    request.headers
      ..set(HttpHeaders.userAgentHeader, 'Lugat')
      ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      return null;
    }
    final body = jsonDecode(await response.transform(utf8.decoder).join());
    if (body is! Map<String, Object?>) return null;
    final tag = body['tag_name'];
    return tag is String && tag.isNotEmpty ? tag : null;
  }

  /// Whether GitHub has a release newer than the installed app; false when
  /// it cannot be reached.
  static Future<bool> isUpdateAvailable() async {
    final info = await PackageInfo.fromPlatform();
    final tag = await fetchLatestTag();
    return tag != null && isNewer(tag, info.version);
  }
}
