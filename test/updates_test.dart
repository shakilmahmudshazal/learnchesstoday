import 'dart:io';

import 'package:chesspro/data/updates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> release(String tag, {String? url}) => {
  'tag_name': tag,
  'assets': [
    {
      'name': apkName,
      'size': 3,
      'browser_download_url':
          url ??
          'https://github.com/shakilmahmudshazal/learnchesstoday/releases/download/$tag/$apkName',
      // SHA-256 of "abc".
      'digest': 'sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    },
  ],
};

void main() {
  test('the version matches pubspec', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('\nversion: $appVersion+'),
    );
  });

  test('only a newer release from the project is offered', () {
    expect(isNewer('1.10.0', '1.9.9'), isTrue);
    expect(isNewer('1.1.0', '1.1.0'), isFalse);
    expect(updateFromRelease(release('v1.0.0'), current: '1.1.0'), isNull);
    expect(updateFromRelease(release('v1.1.0'), current: '1.1.0'), isNull);
    expect(
      updateFromRelease(release('v1.2.0'), current: '1.1.0')!.version,
      '1.2.0',
    );
    expect(
      updateFromRelease(
        release('v9.0.0', url: 'https://example.com/$apkName'),
        current: '1.1.0',
      ),
      isNull,
    );
  });

  test('falls back to the release page when GitHub limits requests', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'api.github.com') return http.Response('', 403);
      return http.Response(
        '',
        302,
        headers: {
          'location': 'https://github.com/shakilmahmudshazal/learnchesstoday/releases/tag/v9.0.0',
        },
      );
    });
    final update = await checkForUpdate(client);
    expect(update!.version, '9.0.0');
    expect(update.url.path, endsWith('/releases/download/v9.0.0/$apkName'));
    expect(await checkForUpdate(client, current: '9.0.0'), isNull);
  });

  test('a download is checked against the published hash', () async {
    final folder = Directory.systemTemp.createTempSync();
    addTearDown(() => folder.deleteSync(recursive: true));
    final update = updateFromRelease(release('v9.0.0'))!;
    final good = MockClient((_) async => http.Response('abc', 200));
    await downloadUpdate(good, update, folder.path);
    expect(File('${folder.path}/$apkName').readAsStringSync(), 'abc');

    final bad = MockClient((_) async => http.Response('abd', 200));
    await expectLater(
      downloadUpdate(bad, update, folder.path),
      throwsA(isA<UpdateFailure>()),
    );
    expect(File('${folder.path}/$apkName').existsSync(), isFalse);
  });
}
