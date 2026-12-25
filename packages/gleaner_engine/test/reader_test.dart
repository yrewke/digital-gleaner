// One engine, two readers: routing, silent fallback, warnings and update.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/args.dart';
import 'package:gleaner_engine/src/engine.dart';
import 'package:gleaner_engine/src/python.dart';
import 'package:gleaner_engine/src/quick.dart';
import 'package:gleaner_engine/src/reader.dart';
import 'package:gleaner_engine/src/runner.dart';
import 'package:gleaner_engine/src/updater.dart';

import 'helpers.dart';

const clip = 'https://www.tiktok.com/@sample.cook/video/7000000000000000001';
const youtube = 'https://www.youtube.com/watch?v=jNQXAC9IVRw';

/// Answers each call with [answer]; a null answer hangs until it is killed.
class ScriptedRunner implements YtDlpRunner {
  ScriptedRunner(this.answer);
  FutureOr<RunResult?> Function(List<String> args, void Function(String) line) answer;
  final calls = <List<String>>[];
  int kills = 0;

  @override
  Future<RunHandle> start(List<String> args) async {
    calls.add(args);
    final lines = StreamController<String>.broadcast();
    final done = Completer<RunResult>();
    Future(() async {
      final r = await answer(args, lines.add);
      if (r != null && !done.isCompleted) done.complete(r);
    });
    return _Handle(lines.stream, done.future, () {
      kills++;
      if (!done.isCompleted) done.complete(const RunResult(1, '', 'killed'));
    });
  }
}

class _Handle implements RunHandle {
  _Handle(this.lines, this.result, this._kill);
  @override
  final Stream<String> lines;
  @override
  final Future<RunResult> result;
  final void Function() _kill;
  @override
  Future<void> kill() async => _kill();
}

class _NoHttp implements Http {
  @override
  Future<List<int>> get(Uri url, {void Function(double fraction)? onProgress}) => throw const HttpException('offline');
}

class MapHttp implements Http {
  MapHttp(this.files);
  final Map<String, List<int>> files;
  @override
  Future<List<int>> get(Uri url, {void Function(double fraction)? onProgress}) async => files['$url'] ?? (throw const HttpException('404'));
}

Map<String, Object?> info({bool complete = true, List<Object?> missing = const [], List<String> errors = const [], bool comments = true}) => {
      'id': '7000000000000000001',
      'extractor_key': 'TikTok',
      'webpage_url': clip,
      'title': 'Three things to do with old bread',
      'description': 'Three things to do\nwith old bread',
      'channel': 'Sample Cook',
      'comment_count': 9,
      'timestamp': 1790000000,
      if (comments)
        'comments': [
          {'id': '11', 'parent': 'root', 'text': 'Toast it first', 'author': '@reader.one', 'like_count': 7},
          {'id': '111', 'parent': '11', 'text': 'Good idea', 'author': '@sample.cook', 'author_is_uploader': true},
        ],
      '_gleaner': {
        'reader': '2026.12.25',
        'transcripts': [
          {'lang': 'ar-SA', 'kind': 'automatic'},
        ],
        'missing': missing,
        'errors': errors,
        if (comments) 'comments': {'held': 2, 'complete': complete, 'passes': [1, 2]},
      },
    };

void main() {
  late Directory root;
  late ScriptedRunner ytDlp, reader;
  late List<String> diagnostics;
  late YtDlpEngine engine;
  late Map<String, Object?> answer;

  setUp(() {
    root = Directory.systemTemp.createTempSync('gleaner_reader_');
    diagnostics = [];
    answer = info();
    reader = ScriptedRunner((args, line) {
      if (args.first == '--version') return const RunResult(0, '2026.12.25\n', '');
      if (args.first == 'probe') return RunResult(0, jsonEncode(answer), '');
      final dir = args[args.indexOf('--out') + 1];
      line('[gleaner] comments 2/9');
      File('$dir/r.info.json').writeAsStringSync(jsonEncode(answer));
      File('$dir/r.ar-SA.vtt').writeAsStringSync('WEBVTT\n\n00:00:00.100 --> 00:00:02.000\nثلاث أفكار\n');
      return const RunResult(0, '', '');
    });
    ytDlp = ScriptedRunner((args, line) {
      if (args.contains('--version')) return const RunResult(0, '2026.11.23\n', '');
      final isTikTok = args.last.contains('tiktok') || args.contains('--load-info-json');
      final body = fixtureText(isTikTok ? 'tiktok_info.json' : 'youtube_info.json');
      if (args.contains('-J')) return RunResult(0, body, '');
      if (args.contains('--write-info-json')) {
        File('${args[args.indexOf('-o') + 1].replaceAll('/r.%(ext)s', '')}/r.info.json').writeAsStringSync(body);
      }
      return const RunResult(0, '', '');
    });
    final store = EngineStore(Directory('${root.path}/data'));
    engine = YtDlpEngine(
      runner: ytDlp,
      reader: reader,
      config: const ArgsConfig(cacheDir: '/cache'),
      store: store,
      updater: Updater(http: _NoHttp(), store: store, target: PythonTarget('yt-dlp', reader), smokeTest: (_) async => null),
      workDir: Directory('${root.path}/work'),
      clock: () => DateTime.utc(2026, 12, 25, 10),
      onDiagnostic: diagnostics.add,
    );
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<Reap> reap(String url, [ReapSettings settings = const ReapSettings()]) async =>
      (await engine.reap(ReapRequest(url, settings)).toList()).whereType<ReapDone>().single.reap;

  group('routing', () {
    test('only single TikTok videos go to the reader', () {
      for (final url in [
        clip,
        'https://www.tiktok.com/@sample.cook/photo/7000000000000000002?lang=ar',
        'https://vm.tiktok.com/ZMabcdef/',
        'https://vt.tiktok.com/ZSabcdef/',
        'https://www.tiktok.com/t/ZTabcdef/',
        'https://m.tiktok.com/v/7000000000000000001.html',
      ]) {
        expect(isTikTokVideo(url), isTrue, reason: url);
      }
      for (final url in [
        youtube,
        'https://www.tiktok.com/@sample.cook',
        'https://www.tiktok.com/tag/bread',
        'https://vm.tiktok.com/',
        'https://nottiktok.com/@a/video/7000000000000000001',
        'https://example.com/?u=https://www.tiktok.com/@a/video/7000000000000000001',
        'hello',
      ]) {
        expect(isTikTokVideo(url), isFalse, reason: url);
      }
    });

    test('a TikTok probe and reap never start yt-dlp', () async {
      expect((await engine.probe(clip) as VideoProbe).video.title, 'Three things to do with old bread');
      await reap(clip);
      expect(ytDlp.calls, isEmpty);
    });

    test('YouTube and TikTok profiles never start the reader', () async {
      await engine.probe(youtube);
      await engine.probe('https://www.tiktok.com/@sample.cook');
      expect(reader.calls, isEmpty);
    });

    test('without a reader yt-dlp reads TikTok', () async {
      final store = EngineStore(Directory('${root.path}/data'));
      final plain = YtDlpEngine(
        runner: ytDlp,
        config: engine.config,
        store: store,
        updater: engine.updater,
        workDir: engine.workDir,
      );
      await plain.probe(clip);
      expect(ytDlp.calls, hasLength(1));
      expect(plain.reader, isNull);
    });
  });

  test('reap: text, comment tree, captions, archive, and a pack that names the real tool', () async {
    final r = await reap(clip);
    expect((r.video.platform, r.video.commentCount, r.description), ('tiktok', 9, 'Three things to do\nwith old bread'));
    expect(r.comments.single.replies.single.isByUploader, isTrue);
    expect((r.transcripts.single.lang, r.transcripts.single.cues.single.text), ('ar-SA', 'ثلاث أفكار'));
    expect(r.warnings, isEmpty);
    expect(engine.archive.read(), {'tiktok 7000000000000000001'});
    expect(Directory('${root.path}/work').listSync(), isEmpty);
    final json = jsonDecode(const GleanerPackExporter().toJson(Pack(created: DateTime.utc(2026), appVersion: '1', reaps: [r]))) as Map;
    final video = (json['videos'] as List).single as Map;
    expect((video['yt_dlp'], video['produced_by']), (null, 'tiktok-reader 2026.12.25'));
  });

  test('presets and languages reach the reader', () async {
    await reap(clip);
    await reap(clip, const ReapSettings(preset: CommentPreset.full, transcriptLangs: ['orig']));
    await reap(clip, const ReapSettings(preset: CommentPreset.none));
    String tail(List<String> a) => a.sublist(a.indexOf('--top')).join(' ');
    expect(reader.calls.map(tail), [
      '--top 1000 --replies 10 --langs orig,en',
      '--top all --replies all --langs orig',
      '--top 0 --replies 0 --langs orig,en',
    ]);
  });

  test('progress shows comments so far of the platform total', () async {
    final events = await engine.reap(const ReapRequest(clip, ReapSettings(preset: CommentPreset.full))).toList();
    final p = events.whereType<ReapProgress>().firstWhere((e) => e.stage == ReapStage.comments);
    expect((p.done, p.total), (2, 9));
    expect(events.whereType<ReapProgress>().last.stage, ReapStage.done);
  });

  test('an incomplete thread is a warning with X of Y, and the reason goes to diagnostics', () async {
    answer = info(complete: false, errors: ['comments: TikTokBlocked: HTTP 429']);
    final r = await reap(clip);
    expect((r.warnings.single.code, r.warnings.single.detail), (WarningCode.partialComments, '2 of 9'));
    expect(diagnostics.first, contains('HTTP 429'));
    expect(diagnostics.last, contains('[1, 2]'));
  });

  test('missing captions map to the warnings the UI knows', () async {
    answer = info(missing: [
      ['noTranscript', 'orig'],
      ['translationUnavailable', 'en'],
    ]);
    expect((await reap(clip)).warnings.map((w) => w.code), [WarningCode.noTranscript, WarningCode.translationUnavailable]);
  });

  group('fallback', () {
    setUp(() => reader.answer = (args, line) => const RunResult(1, '', 'ERROR: [TikTok] TikTokBlocked: HTTP 403'));

    test('probe: yt-dlp answers, the reason goes to diagnostics', () async {
      expect((await engine.probe(clip) as VideoProbe).video.channel, 'Scout, Suki & Stella');
      expect(diagnostics.single, contains('HTTP 403'));
    });

    test('reap: succeeds through yt-dlp and never says the comments are closed', () async {
      final r = await reap(clip);
      expect((r.engineVersion, r.producedBy), ('2026.11.23', null));
      final codes = r.warnings.map((w) => w.code);
      expect(codes, contains(WarningCode.partialComments));
      expect(codes, isNot(contains(WarningCode.commentsDisabled)));
      expect(diagnostics.single, contains('HTTP 403'));
      expect(Directory('${root.path}/work').listSync(), isEmpty);
    });

    test('no comments asked: no comment warning', () async {
      final r = await reap(clip, const ReapSettings(preset: CommentPreset.none));
      expect(r.warnings.map((w) => w.code), isNot(contains(WarningCode.partialComments)));
    });

    test('unreadable output counts as a failure too', () async {
      reader.answer = (args, line) => const RunResult(0, '', '');
      expect((await reap(clip)).producedBy, isNull);
      expect(diagnostics, hasLength(1));
    });

    test('both fail: the error is the one yt-dlp gives', () async {
      ytDlp.answer = (args, line) => const RunResult(1, '', 'ERROR: [TikTok] 7: Video unavailable');
      await expectLater(engine.reap(const ReapRequest(clip)).toList(),
          throwsA(isA<GleanerError>().having((e) => e.code, 'code', ErrorCode.unavailable)));
    });
  });

  test('cancel kills the reader, leaves no files and starts nothing else', () async {
    final started = Completer<void>();
    reader.answer = (args, line) {
      File('${args[args.indexOf('--out') + 1]}/r.part').writeAsStringSync('x');
      started.complete();
      return null;
    };
    final sub = engine.reap(const ReapRequest(clip)).listen((_) {}, onError: (Object e) => fail('$e'));
    await started.future;
    await sub.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(reader.kills, 1);
    expect(ytDlp.calls, isEmpty);
    expect(Directory('${root.path}/work').listSync(), isEmpty);
    expect(diagnostics, isEmpty);
  });

  group('update', () {
    const api = 'https://example.invalid/reader/latest';
    final zip = utf8.encode('zip bytes');
    Map<String, List<int>> release(String sha) => {
          api: utf8.encode(jsonEncode({
            'tag_name': '2027.01.01',
            'assets': [
              for (final n in [readerAsset, 'SHA2-256SUMS']) {'name': n, 'browser_download_url': 'https://example.invalid/$n'},
            ],
          })),
          'https://example.invalid/$readerAsset': zip,
          'https://example.invalid/SHA2-256SUMS': utf8.encode('$sha  $readerAsset\n'),
        };
    late EngineStore readerStore;

    YtDlpEngine withReaderSource(String? source, {String? sha, String? problem}) {
      readerStore = EngineStore(Directory('${root.path}/data/reader'));
      final main = EngineStore(Directory('${root.path}/data'))..write(const EngineState(active: '2026.11.23'));
      final unpack = ScriptedRunner((args, line) => const RunResult(0, '', ''));
      return YtDlpEngine(
        runner: ytDlp,
        reader: reader,
        config: engine.config,
        store: main,
        // yt-dlp itself is up to date in these tests.
        updater: Updater(
          http: MapHttp({
            latestReleaseApi: utf8.encode(jsonEncode({
              'tag_name': '2026.11.23',
              'assets': [
                for (final n in ['yt-dlp', 'SHA2-256SUMS']) {'name': n, 'browser_download_url': 'https://example.invalid/$n'},
              ],
            })),
          }),
          store: main,
          target: PythonTarget('yt-dlp', unpack),
          smokeTest: (_) async => null,
        ),
        readerUpdater: Updater(
          http: MapHttp(release(sha ?? '${sha256.convert(zip)}')),
          store: readerStore,
          target: PythonTarget(readerAsset, unpack),
          smokeTest: (_) async => problem,
          releaseApi: source,
        ),
        workDir: engine.workDir,
      );
    }

    test('one button, one result: a reader update counts as updated', () async {
      final events = await withReaderSource(api).update().toList();
      expect(events.whereType<UpdateFinished>(), hasLength(1));
      final done = events.last as UpdateFinished;
      expect((done.outcome, done.version), (UpdateOutcome.updated, '2026.11.23'));
      expect(pythonLibs(readerStore), ['${root.path}/data/reader/versions/2027.01.01']);
    });

    test('without a source only yt-dlp is checked', () async {
      final done = (await withReaderSource(null).update().toList()).last as UpdateFinished;
      expect((done.outcome, done.detail), (UpdateOutcome.upToDate, null));
    });

    test('wrong checksum and failed smoke test keep the bundled reader', () async {
      var done = (await withReaderSource(api, sha: '0' * 64).update().toList()).last as UpdateFinished;
      expect(done.outcome, UpdateOutcome.failed);
      expect(done.detail, contains('SHA-256'));
      done = (await withReaderSource(api, problem: 'cannot import').update().toList()).last as UpdateFinished;
      expect(done.outcome, UpdateOutcome.rolledBack);
      expect(done.detail, contains('cannot import'));
      expect(pythonLibs(readerStore), isEmpty);
    });

    test('status lists both tools for diagnostics', () async {
      expect((await engine.status()).parts, ['yt-dlp 2026.11.23', 'tiktok-reader 2026.12.25']);
    });
  });
}
