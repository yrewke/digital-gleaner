import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_engine/src/quickjs.dart';
import 'package:gleaner_engine/src/updater.dart';

class FakeHttp implements Http {
  FakeHttp(this.body);
  final List<int>? body;
  int calls = 0;
  @override
  Future<List<int>> get(Uri url, {void Function(double)? onProgress}) async {
    calls++;
    return body ?? (throw const HttpException('offline'));
  }
}

void main() {
  final good = utf8.encode('qjs binary');
  final sha = sha256.convert(good).toString();
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('gleaner_qjs_'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<String?> ensure(FakeHttp http) =>
      ensureQuickJs(shipped: '${root.path}/app/qjs.exe', cacheDir: Directory('${root.path}/cache'), http: http, sha: sha, url: 'https://x/qjs.exe');

  test('shipped qjs.exe with the pinned hash is used as is', () async {
    File('${root.path}/app/qjs.exe')
      ..createSync(recursive: true)
      ..writeAsBytesSync(good);
    final http = FakeHttp(null);
    expect(await ensure(http), '${root.path}/app/qjs.exe');
    expect(http.calls, 0);
  });

  test('changed shipped file: verified download goes to the cache, then is reused', () async {
    File('${root.path}/app/qjs.exe')
      ..createSync(recursive: true)
      ..writeAsBytesSync(utf8.encode('tampered'));
    final http = FakeHttp(good);
    final path = await ensure(http);
    expect(path, '${root.path}/cache/qjs-$sha.exe');
    expect(File(path!).readAsBytesSync(), good);
    expect(await ensure(http), path);
    expect(http.calls, 1);
  });

  test('bad download or no network gives null, nothing written', () async {
    expect(await ensure(FakeHttp(utf8.encode('evil'))), isNull);
    expect(await ensure(FakeHttp(null)), isNull);
    expect(Directory('${root.path}/cache').existsSync(), isFalse);
  });

  test('pinned constants look sane', () {
    expect(quickJsSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(quickJsUrl, contains(quickJsTag));
  });
}
