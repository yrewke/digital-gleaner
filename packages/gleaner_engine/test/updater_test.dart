import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/updater.dart';

const tag = '2026.11.23';
final asset = utf8.encode('new yt-dlp zipapp');
final assetUrl = Uri.parse('https://github.com/yt-dlp/yt-dlp/releases/download/$tag/yt-dlp');
final sumsUrl = Uri.parse('https://github.com/yt-dlp/yt-dlp/releases/download/$tag/SHA2-256SUMS');

class FakeHttp implements Http {
  FakeHttp(this.responses);
  final Map<Uri, List<int>> responses;
  @override
  Future<List<int>> get(Uri url, {void Function(double)? onProgress}) async =>
      responses[url] ?? (throw HttpException('404', uri: url));
}

class FakeTarget implements InstallTarget {
  final activated = <String?>[];
  @override
  String get assetName => 'yt-dlp';
  @override
  Future<void> install(List<int> bytes, Directory dir) async => File('${dir.path}/yt-dlp').writeAsBytesSync(bytes);
  @override
  Future<void> activate(Directory? dir) async => activated.add(dir?.uri.pathSegments.where((s) => s.isNotEmpty).last);
}

Map<Uri, List<int>> release({String sha = '', List<int>? body}) => {
      Uri.parse(latestReleaseApi): utf8.encode(jsonEncode({
        'tag_name': tag,
        'assets': [
          {'name': 'yt-dlp', 'browser_download_url': '$assetUrl'},
          {'name': 'yt-dlp.exe', 'browser_download_url': 'https://x/yt-dlp.exe'},
          {'name': 'SHA2-256SUMS', 'browser_download_url': '$sumsUrl'},
        ],
      })),
      sumsUrl: utf8.encode('${'0' * 64}  yt-dlp.exe\n${sha.isEmpty ? sha256.convert(asset) : sha}  yt-dlp\n'),
      assetUrl: body ?? asset,
    };

void main() {
  late Directory root;
  late EngineStore store;
  late FakeTarget target;

  setUp(() {
    root = Directory.systemTemp.createTempSync('gleaner_updater_');
    store = EngineStore(root);
    target = FakeTarget();
  });
  tearDown(() => root.deleteSync(recursive: true));

  Updater updater(Map<Uri, List<int>> responses, {String? smokeProblem}) => Updater(
        http: FakeHttp(responses),
        store: store,
        target: target,
        smokeTest: (v) async => smokeProblem,
        clock: () => DateTime.utc(2026, 12, 4),
      );

  test('fresh install from bundled: verified, activated, previous kept', () async {
    final events = await updater(release()).update().toList();
    expect(events.whereType<UpdateProgress>().map((e) => e.stage), [
      UpdateStage.checking,
      UpdateStage.downloading,
      UpdateStage.downloading,
      UpdateStage.verifying,
      UpdateStage.smokeTest,
    ]);
    final done = events.last as UpdateFinished;
    expect((done.outcome, done.version), (UpdateOutcome.updated, tag));
    final s = store.read();
    expect((s.active, s.previous, s.lastSmokeTestOk), (tag, bundled, true));
    expect(s.lastChecked, DateTime.utc(2026, 12, 4));
    expect(target.activated, [tag]);
    expect(File('${store.versionDir(tag).path}/yt-dlp').readAsBytesSync(), asset);
  });

  test('up to date: no download, lastChecked saved', () async {
    store.write(const EngineState(active: tag));
    final events = await updater(release()).update().toList();
    expect((events.last as UpdateFinished).outcome, UpdateOutcome.upToDate);
    expect(store.read().lastChecked, DateTime.utc(2026, 12, 4));
    expect(target.activated, isEmpty);
  });

  test('hash mismatch: nothing installed or activated', () async {
    final events = await updater(release(body: utf8.encode('tampered'))).update().toList();
    final done = events.last as UpdateFinished;
    expect((done.outcome, done.version), (UpdateOutcome.failed, bundled));
    expect(done.detail, contains('SHA-256'));
    expect(target.activated, isEmpty);
    expect(store.versionDir(tag).existsSync(), isFalse);
  });

  test('failed smoke test rolls back to the kept version', () async {
    store.write(const EngineState(active: '2026.10.01', previous: bundled, lastSmokeTestOk: true));
    final events = await updater(release(), smokeProblem: 'no title').update().toList();
    final done = events.last as UpdateFinished;
    expect((done.outcome, done.version), (UpdateOutcome.rolledBack, '2026.10.01'));
    expect(done.detail, contains('no title'));
    expect(target.activated, [tag, '2026.10.01']);
    expect(store.read().active, '2026.10.01');
    expect(store.versionDir(tag).existsSync(), isFalse);
  });

  test('the smoke test runs the new version, everything else the recorded one', () async {
    store.write(const EngineState(active: '2026.10.01'));
    for (final problem in [null, 'broken']) {
      String? tested;
      final u = Updater(http: FakeHttp(release()), store: store, target: target, smokeTest: (_) async {
        tested = store.running;
        return problem;
      });
      if (problem != null) store.write(const EngineState(active: '2026.10.01'));
      await u.update().toList();
      expect(tested, tag);
      expect(store.running, problem == null ? tag : '2026.10.01');
    }
  });

  test('rollback from bundled restores bundled (null dir)', () async {
    await updater(release(), smokeProblem: 'x').update().toList();
    expect(target.activated, [tag, null]);
  });

  test('check failure is reported, never thrown', () async {
    final events = await updater({}).update().toList();
    expect((events.last as UpdateFinished).outcome, UpdateOutcome.failed);
  });

  test('after a second update only active and previous versions remain', () async {
    store.write(const EngineState(active: '2026.10.01', previous: '2026.09.01'));
    for (final t in ['2026.09.01', '2026.10.01', '2026.08.01']) {
      store.versionDir(t).createSync(recursive: true);
    }
    await updater(release()).update().toList();
    final left = Directory('${root.path}/versions').listSync().map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last).toSet();
    expect(left, {tag, '2026.10.01'});
  });

  test('manual rollBack swaps active and previous', () async {
    store.write(const EngineState(active: tag, previous: '2026.10.01'));
    final s = await updater(release()).rollBack();
    expect((s!.active, s.previous), ('2026.10.01', tag));
    expect(target.activated, ['2026.10.01']);
    store.write(const EngineState());
    expect(await updater(release()).rollBack(), isNull);
  });

  test('corrupt state file falls back to bundled', () {
    root.createSync(recursive: true);
    File('${root.path}/state.json').writeAsStringSync('{not json');
    expect(store.read().active, bundled);
  });

  test('app killed after activate: recover switches back and cleans up', () async {
    store.write(const EngineState(active: '2026.11.01', previous: bundled));
    store.versionDir('2026.11.01').createSync(recursive: true);
    store.versionDir(tag).createSync(recursive: true);
    store.pending = tag; // marker left by a cut-off install
    expect(await updater({}).recover(), isTrue);
    expect(target.activated, ['2026.11.01']);
    expect(store.versionDir(tag).existsSync(), isFalse);
    expect(store.versionDir('2026.11.01').existsSync(), isTrue);
    expect(store.pending, isNull);
    expect(store.read().active, '2026.11.01');
  });

  test('recover without a marker does nothing', () async {
    expect(await updater({}).recover(), isFalse);
    expect(target.activated, isEmpty);
  });

  test('a finished update or rollback leaves no marker', () async {
    await updater(release()).update().drain<void>();
    expect(store.pending, isNull);
    await updater(release(), smokeProblem: 'bad').update().drain<void>();
    expect(store.pending, isNull);
  });

  test('SHA2-256SUMS parsing and release parsing', () {
    final h = 'a' * 64;
    expect(expectedSha256('$h *yt-dlp_win.zip\n${'b' * 64}  yt-dlp\n', 'yt-dlp_win.zip'), h);
    expect(expectedSha256('$h  yt-dlp_win.zip', 'yt-dlp'), isNull);
    expect(() => parseRelease({'tag_name': tag, 'assets': []}, 'yt-dlp'), throwsFormatException);
  });
}
