import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Must match `version` in pubspec.yaml; a test checks this.
const appVersion = '1.2.0';

const _repository = 'shakilmahmudshazal/learnchesstoday';
const _latestRelease =
    'https://api.github.com/repos/$_repository/releases/latest';
const apkName = 'learnchesstoday.apk';

class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.url,
    required this.size,
    this.sha256,
  });
  final String version;
  final Uri url;
  final int size;
  final String? sha256;
}

class UpdateFailure implements Exception {
  const UpdateFailure(this.message);
  final String message;
}

/// Whether [version], such as `1.2.0`, is later than [than].
bool isNewer(String version, String than) {
  List<int> parts(String v) => [
    for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0,
  ];
  final a = parts(version), b = parts(than);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// The update described by a GitHub release, or null if it is not newer.
AppUpdate? updateFromRelease(
  Map<String, dynamic> release, {
  String current = appVersion,
}) {
  final tag = '${release['tag_name']}'.replaceFirst(RegExp('^v'), '');
  if (!isNewer(tag, current)) return null;
  for (final asset in release['assets'] as List? ?? []) {
    if (asset is! Map || asset['name'] != apkName) continue;
    final url = Uri.tryParse('${asset['browser_download_url']}');
    // Only ever fetch from the project's own releases.
    if (url == null ||
        url.scheme != 'https' ||
        url.host != 'github.com' ||
        !url.path.startsWith('/shakilmahmudshazal/learnchesstoday/')) {
      continue;
    }
    final digest = asset['digest'];
    return AppUpdate(
      version: tag,
      url: url,
      size: (asset['size'] as num?)?.toInt() ?? 0,
      sha256: digest is String && digest.startsWith('sha256:')
          ? digest.substring(7)
          : null,
    );
  }
  return null;
}

Future<AppUpdate?> checkForUpdate(
  http.Client client, {
  String current = appVersion,
}) async {
  try {
    final response = await client
        .get(Uri.parse(_latestRelease))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode == 200) {
      return updateFromRelease(
        jsonDecode(response.body) as Map<String, dynamic>,
        current: current,
      );
    }
    // GitHub limits this per network address, which mobile users share.
    return await _fromReleasePage(client, current);
  } on UpdateFailure {
    rethrow;
  } on Object {
    throw const UpdateFailure(
      'Could not check for updates. Check your connection and try again.',
    );
  }
}

/// The release page redirects to the latest version, with no request limit.
/// It gives no hash; Android still checks the signature when installing.
Future<AppUpdate?> _fromReleasePage(http.Client client, String current) async {
  final request = http.Request(
    'GET',
    Uri.https('github.com', '/$_repository/releases/latest'),
  )..followRedirects = false;
  final response = await client
      .send(request)
      .timeout(const Duration(seconds: 20));
  final tag = RegExp(r'/releases/tag/(v[0-9.]+)$')
      .firstMatch(response.headers['location'] ?? '')?[1];
  if (tag == null) {
    throw UpdateFailure(
      'Could not check for updates (GitHub answered ${response.statusCode}).',
    );
  }
  return updateFromRelease({
    'tag_name': tag,
    'assets': [
      {
        'name': apkName,
        'browser_download_url':
            'https://github.com/$_repository/releases/download/$tag/$apkName',
      },
    ],
  }, current: current);
}

/// Saves the APK into [folder] and verifies it.
Future<void> downloadUpdate(
  http.Client client,
  AppUpdate update,
  String folder, {
  void Function(double fraction)? onProgress,
}) async {
  final file = File('$folder/$apkName');
  try {
    final response = await client.send(http.Request('GET', update.url));
    if (response.statusCode != 200) {
      throw const UpdateFailure('The download failed. Try again.');
    }
    final total = response.contentLength ?? update.size;
    final sink = file.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 30),
      )) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call((received / total).clamp(0, 1));
      }
    } finally {
      await sink.close();
    }
    final expected = update.sha256;
    if (expected != null &&
        '${await sha256.bind(file.openRead()).first}' != expected) {
      await file.delete();
      throw const UpdateFailure('The download was damaged. Try again.');
    }
  } on UpdateFailure {
    rethrow;
  } on Object {
    throw const UpdateFailure('The download failed. Try again.');
  }
}
