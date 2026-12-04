import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/args.dart';
import 'package:gleaner_engine/src/engine.dart';
import 'package:gleaner_engine/src/quickjs.dart';
import 'package:gleaner_engine/src/runner.dart';
import 'package:gleaner_engine/src/updater.dart';

class FakeHttp implements Http {
  FakeHttp(this.body);
  final List<int>? body;
  final urls = <Uri>[];
  @override
  Future<List<int>> get(Uri url, {void Function(double)? onProgress}) async {
    urls.add(url);
    if (url.host == 'x') return body ?? (throw const HttpException('offline'));
    throw const HttpException('no release in this test');
  }
}

class NoRunner implements YtDlpRunner {
  @override
  Future<RunHandle> start(List<String> args) => throw const RunnerStartException('unused');
}

void main() {
  final good = utf8.encode('qjs binary');
  final sha = sha256.convert(good).toString();
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('gleaner_qjs_'));
  tearDown(() => root.deleteSync(recursive: true));

  QuickJs qjs() => QuickJs(shipped: '${root.path}/app/qjs.exe', cacheDir: Directory('${root.path}/cache'), sha: sha, url: 'https://x/qjs.exe');
  void ship(List<int> bytes) => File('${root.path}/app/qjs.exe')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);

  test('locate: shipped file with the pinned hash', () {
    ship(good);
    final q = qjs();
    expect(q.locate(), '${root.path}/app/qjs.exe');
    expect(q.jsRuntimeArg, 'quickjs:${root.path}/app/qjs.exe');
    expect(q.problem, isNull);
  });

  test('locate: missing or changed file means degraded, with a reason', () {
    final q = qjs();
    expect(q.locate(), isNull);
    expect(q.problem, 'qjs.exe missing');
    ship(utf8.encode('tampered'));
    expect(q.locate(), isNull);
    expect(q.problem, contains('hash does not match'));
    expect(q.jsRuntimeArg, isNull);
  });

  test('fetch: verified copy in the cache, found again by locate', () async {
    final q = qjs()..locate();
    expect(await q.fetch(FakeHttp(good)), isNull);
    expect(q.path, '${root.path}/cache/qjs-$sha.exe');
    expect(qjs().locate(), q.path);
  });

  test('fetch: bad bytes or no network leave it degraded, nothing written', () async {
    final q = qjs();
    expect(await q.fetch(FakeHttp(utf8.encode('evil'))), contains('mismatch'));
    expect(await q.fetch(FakeHttp(null)), contains('download failed'));
    expect(q.path, isNull);
    expect(Directory('${root.path}/cache').existsSync(), isFalse);
  });

  test('engine: no network at start; update() fetches qjs.exe first', () async {
    final q = qjs()..locate();
    final http = FakeHttp(good);
    final store = EngineStore(Directory('${root.path}/data'));
    final engine = YtDlpEngine(
      runner: NoRunner(),
      config: ArgsConfig(cacheDir: '/c', jsRuntime: () => q.jsRuntimeArg),
      store: store,
      updater: Updater(http: http, store: store, target: _NoTarget(), smokeTest: (_) async => null),
      workDir: Directory('${root.path}/work'),
      quickJs: q,
      http: http,
    );
    expect(engine.jsRuntimeOk, isFalse);
    expect(engine.jsRuntimeProblem, 'qjs.exe missing');
    expect(http.urls, isEmpty);
    expect(engine.config.base, isNot(contains('--js-runtimes')));
    final before = await engine.status();
    expect((before.jsRuntimeOk, before.jsRuntimeProblem), (false, 'qjs.exe missing'));

    final events = await engine.update().toList();
    expect(http.urls.first, Uri.parse('https://x/qjs.exe'));
    expect(engine.jsRuntimeOk, isTrue);
    expect(engine.config.base, contains('--js-runtimes'));
    final after = await engine.status();
    expect((after.jsRuntimeOk, after.jsRuntimeProblem), (true, null));
    expect((events.last as UpdateFinished).outcome, UpdateOutcome.failed); // no release in this test
  });

  test('pinned constants look sane', () {
    expect(quickJsSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(quickJsUrl, contains(quickJsTag));
  });
}

class _NoTarget implements InstallTarget {
  @override
  String get assetName => 'yt-dlp';
  @override
  Future<void> install(List<int> bytes, Directory dir) async {}
  @override
  Future<void> activate(Directory? dir) async {}
}
