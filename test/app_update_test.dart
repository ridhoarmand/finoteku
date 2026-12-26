import 'package:finoteku/models/app_update_model.dart';
import 'package:finoteku/services/app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each APK kind updates to its own kind, for the phone ABI', () {
    String url(List<String> names, {required bool notif, String abi = 'arm64-v8a'}) => AppRelease.fromGitHubJson(
      {
        'tag_name': 'v1.0.0',
        'assets': [for (final n in names) {'name': n, 'browser_download_url': n}],
      },
      abis: [abi],
      notif: notif,
    ).downloadUrl;
    // "-notif" listed first, so a loose match would pick it
    const all = ['f-arm64-v8a-notif.apk', 'f-armeabi-v7a-notif.apk', 'f-arm64-v8a.apk', 'f-universal.apk'];
    expect(url(all, notif: false), 'f-arm64-v8a.apk');
    expect(url(all, notif: true), 'f-arm64-v8a-notif.apk');
    expect(url(all, notif: false, abi: 'x86'), 'f-universal.apk');
    expect(url(all, notif: true, abi: 'x86'), 'f-universal.apk');
  });

  test('version names compare part by part, not as text', () {
    expect(isNewerRelease('0.5.3', null, '0.5.2', 11), isTrue);
    expect(isNewerRelease('0.10.0', null, '0.9.9', 50), isTrue);
    expect(isNewerRelease('0.5.2', null, '0.5.3', 1), isFalse);
    expect(isNewerRelease('v1.0.0', null, '0.9.0', 1), isTrue);
  });

  test('same name: build number decides; "+N" in a name is not glued to the patch', () {
    expect(isNewerRelease('0.5.3', 13, '0.5.3', 12), isTrue);
    expect(isNewerRelease('0.5.3', 12, '0.5.3', 12), isFalse);
    expect(isNewerRelease('0.5.3', null, '0.5.3', 12), isFalse);
    expect(isNewerRelease('0.5.3+12', null, '0.5.12', 1), isFalse);
  });
}
