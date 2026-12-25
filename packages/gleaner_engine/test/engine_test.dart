import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/args.dart';
import 'package:gleaner_engine/src/engine.dart';
import 'package:gleaner_engine/src/runner.dart';
import 'package:gleaner_engine/src/updater.dart';

import 'helpers.dart';

const zoo = 'https://www.youtube.com/watch?v=jNQXAC9IVRw';
const channel = 'https://www.youtube.com/@jawed';

/// Plays yt-dlp: answers by argument shape and writes the files yt-dlp would.
class FakeRunner implements YtDlpRunner {
  final calls = <List<String>>[];
  int kills = 0;

  /// Override per test: return null to use the default behaviour.
  FutureOr<RunResult>? Function(List<String> args)? answerFor;
  bool hang = false;

  /// Lines every run prints first, before [answerFor] or the default answer.
  List<String> extraLines = const [];
  bool failStart = false;

  @override
  Future<RunHandle> start(List<String> args) async {
    if (failStart) throw const RunnerStartException('yt-dlp not found');
    calls.add(args);
    final lines = StreamController<String>.broadcast();
    final done = Completer<RunResult>();
    final h = _Handle(lines.stream, done.future, () {
      kills++;
      if (!done.isCompleted) done.complete(const RunResult(1, '', 'killed'));
    });
    Future(() async {
      if (hang) return;
      final r = await _answer(args, lines);
      if (!done.isCompleted) done.complete(r);
    });
    return h;
  }

  Future<RunResult> _answer(List<String> args, StreamController<String> lines) async {
    extraLines.forEach(lines.add);
    final o = answerFor?.call(args);
    if (o != null) return o;
    if (args.contains('--version')) return const RunResult(0, '2026.11.23\n', '');
    if (args.contains('-J')) {
      final name = args.last.contains('@') ? 'channel_flat.json' : 'youtube_info.json';
      return RunResult(0, fixtureText(name), '');
    }
    final dir = args[args.indexOf('-o') + 1].replaceAll('/r.%(ext)s', '');
    if (args.contains('--write-info-json')) {
      lines.add('[youtube] Downloading comment API JSON page 1 (20/~10642675)');
      lines.add('[youtube] Extracted 5 comments');
      File('$dir/r.info.json').writeAsStringSync(fixtureText('youtube_info.json'));
    } else if (args.contains('--load-info-json')) {
      final keys = args[args.indexOf('--sub-langs') + 1].split(',').map((k) => k.substring(1, k.length - 1));
      for (final k in keys) {
        File('$dir/r.$k.vtt').writeAsStringSync(fixtureText('auto_en_orig.vtt'));
      }
    }
    return const RunResult(0, '', '');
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

void main() {
  late Directory root;
  late FakeRunner runner;
  late YtDlpEngine engine;

  setUp(() {
    root = Directory.systemTemp.createTempSync('gleaner_engine_');
    runner = FakeRunner();
    final store = EngineStore(Directory('${root.path}/data'));
    engine = YtDlpEngine(
      runner: runner,
      config: const ArgsConfig(cacheDir: '/cache'),
      store: store,
      updater: Updater(http: _NoHttp(), store: store, target: _NoTarget(), smokeTest: (_) async => null),
      workDir: Directory('${root.path}/work'),
      clock: () => DateTime.utc(2026, 12, 4, 10),
    );
  });
  tearDown(() => root.deleteSync(recursive: true));

  test('probe: a video link gives a VideoProbe', () async {
    final p = await engine.probe(zoo);
    expect((p as VideoProbe).video.title, 'Me at the zoo');
    expect(runner.calls.single, containsAll(['-J', '--flat-playlist', '--no-js-runtimes', zoo]));
  });

  test('a placeholder title is asked again with JS when the caller wants that', () async {
    runner.answerFor = (args) {
      if (!args.contains('--no-js-runtimes')) return const RunResult(1, '', 'ERROR: [youtube] jNQXAC9IVRw: Video unavailable');
      const info = '{"id": "jNQXAC9IVRw", "title": "youtube video #jNQXAC9IVRw", "extractor_key": "Youtube"}';
      if (args.contains('-J')) return const RunResult(0, info, '');
      File('${args[args.indexOf('-o') + 1].replaceAll('/r.%(ext)s', '')}/r.info.json').writeAsStringSync(info);
      return const RunResult(0, '', '');
    };
    final strict = YtDlpEngine(
        runner: runner, config: engine.config, store: engine.store, updater: engine.updater, workDir: engine.workDir, checkPlaceholder: true);
    final unavailable = throwsA(isA<GleanerError>().having((e) => e.code, 'code', ErrorCode.unavailable));
    await expectLater(strict.probe(zoo), unavailable);
    await expectLater(strict.reap(const ReapRequest(zoo)).drain<void>(), unavailable);
    expect((await engine.probe(zoo) as VideoProbe).video.title, startsWith('youtube video #'));
  });

  test('probe retries once with JS after a failed no-JS run', () async {
    runner.answerFor = (args) => args.contains('--no-js-runtimes') ? const RunResult(1, '', 'extraction failed') : null;
    expect(await engine.probe(zoo), isA<VideoProbe>());
    expect(runner.calls, hasLength(2));
    expect(runner.calls.last, isNot(contains('--no-js-runtimes')));
  });

  test('probe: text without a link is unsupported, no process started', () async {
    await expectLater(engine.probe('hello there'), throwsA(isA<GleanerError>().having((e) => e.code, 'code', ErrorCode.unsupportedLink)));
    expect(runner.calls, isEmpty);
  });

  test('probe: a channel gives the first page; reaped videos are skipped', () async {
    engine.archive.add('youtube aaaaaaaaaaa');
    final p = await engine.probe(channel) as CollectionProbe;
    expect(p.page.kind, CollectionKind.channel);
    expect(p.page.entries.map((e) => e.id), ['bbbbbbbbbbb', 'jNQXAC9IVRw']);
    expect(runner.calls.single, contains('--no-js-runtimes'));
  });

  test('list passes the tab and limit', () async {
    final page = await engine.list(const ListRequest(channel, tab: CollectionTab.shorts, limit: 2, skipReaped: false));
    expect(runner.calls.single, containsAllInOrder(['--playlist-end', '3', '$channel/shorts']));
    expect(page.hasMore, isTrue);
  });

  test('reap: two runs, progress in order, full Reap, archive, temp folder removed', () async {
    final events = await engine.reap(const ReapRequest(zoo)).toList();
    final stages = events.whereType<ReapProgress>().map((e) => e.stage).toList();
    expect(stages.first, ReapStage.info);
    expect(stages, containsAllInOrder([ReapStage.comments, ReapStage.description, ReapStage.transcript, ReapStage.done]));
    final reap = (events.last as ReapDone).reap;
    expect(reap.video.id, 'jNQXAC9IVRw');
    expect(reap.video.commentCount, 10642675); // from the progress line, not the fetched count
    expect(reap.engineVersion, '2026.11.23');
    expect(reap.reapedAt, DateTime.utc(2026, 12, 4, 10));
    expect(reap.description, isNotEmpty);
    expect(reap.chapters, hasLength(3));
    expect(reap.transcripts.single.lang, 'en');
    expect(reap.transcripts.single.kind, TranscriptKind.manual);
    expect(reap.transcripts.single.name, 'English');
    expect(reap.transcripts.single.cues, isNotEmpty);
    expect(reap.comments, hasLength(3));
    expect(reap.comments.first.replies, hasLength(2));
    expect(reap.warnings, isEmpty);
    expect(engine.archive.read(), contains('youtube jNQXAC9IVRw'));
    expect(Directory('${root.path}/work').listSync(), isEmpty);

    final extract = runner.calls.firstWhere((a) => a.contains('--write-info-json'));
    expect(runner.calls.where((a) => a.contains('--write-info-json')), hasLength(1));
    expect(extract, contains('--no-js-runtimes'));
    expect(extract, isNot(contains('--write-subs')));
    final subs = runner.calls.firstWhere((a) => a.contains('--load-info-json'));
    expect(subs, contains('--no-js-runtimes'));
    expect(subs[subs.indexOf('--sub-langs') + 1], r'^en$');
  });

  for (final missing in ['comments', 'invalid JSON', 'failed exit']) {
    test('reap retries once when the first extraction has $missing', () async {
      runner.answerFor = (args) {
        if (!args.contains('--write-info-json')) return null;
        final output = File(args[args.indexOf('-o') + 1].replaceAll('r.%(ext)s', 'r.info.json'));
        if (!args.contains('--no-js-runtimes')) {
          expect(output.existsSync(), isFalse);
          return null;
        }
        final info = jsonDecode(fixtureText('youtube_info.json')) as Map;
        if (missing == 'comments') info['comments'] = [];
        output.writeAsStringSync(missing == 'invalid JSON' ? '{' : jsonEncode(info));
        return missing == 'failed exit' ? const RunResult(1, '', 'extraction failed') : const RunResult(0, '', '');
      };
      final events = await engine.reap(const ReapRequest(zoo)).toList();
      final reap = (events.last as ReapDone).reap;
      expect(reap.transcripts, isNotEmpty);
      expect(reap.comments, isNotEmpty);
      expect(runner.calls.where((a) => a.contains('--write-info-json')), hasLength(2));
      expect(runner.calls.firstWhere((a) => a.contains('--load-info-json')), isNot(contains('--no-js-runtimes')));
    });
  }

  for (final missing in ['captions', 'comments']) {
    test('reap does not retry when no-JS info lists no $missing', () async {
      runner.answerFor = (args) {
        if (!args.contains('--write-info-json')) return null;
        final output = File(args[args.indexOf('-o') + 1].replaceAll('r.%(ext)s', 'r.info.json'));
        final info = jsonDecode(fixtureText('youtube_info.json')) as Map;
        if (missing == 'captions') info..remove('subtitles')..remove('automatic_captions');
        if (missing == 'comments') info..['comments'] = []..['comment_count'] = 0;
        output.writeAsStringSync(jsonEncode(info));
        return const RunResult(0, '', '');
      };
      final reap = ((await engine.reap(const ReapRequest(zoo)).toList()).last as ReapDone).reap;
      expect(missing == 'captions' ? reap.transcripts : reap.comments, isEmpty);
      expect(runner.calls.where((a) => a.contains('--write-info-json')), hasLength(1));
    });
  }

  test('reap: zero comments but the progress line reports a total retries with JS', () async {
    var extracts = 0;
    runner.answerFor = (args) {
      if (!args.contains('--write-info-json') || ++extracts > 1) return null;
      // First, no-JS extraction: the progress line reports a total, the info has no comments.
      final output = File(args[args.indexOf('-o') + 1].replaceAll('r.%(ext)s', 'r.info.json'));
      final info = jsonDecode(fixtureText('youtube_info.json')) as Map;
      info..['comments'] = []..['comment_count'] = 0;
      output.writeAsStringSync(jsonEncode(info));
      return const RunResult(0, '', '');
    };
    runner.extraLines = ['[youtube] Downloading comment API JSON page 1 (0/~4321)'];
    final reap = ((await engine.reap(const ReapRequest(zoo)).toList()).last as ReapDone).reap;
    expect(reap.comments, isNotEmpty);
    expect(extracts, 2);
  });

  test('reap retries after no-JS subtitle download produces no captions', () async {
    runner.answerFor = (args) => args.contains('--load-info-json') && args.contains('--no-js-runtimes')
        ? const RunResult(0, '', '')
        : null;
    final events = await engine.reap(const ReapRequest(zoo)).toList();
    expect((events.last as ReapDone).reap.transcripts.single.cues, isNotEmpty);
    expect(runner.calls.where((a) => a.contains('--write-info-json')), hasLength(2));
    expect(runner.calls.where((a) => a.contains('--load-info-json')), hasLength(2));
  });

  test('reap with comments off and original only: no comment flags, chapters off', () async {
    final events = await engine
        .reap(const ReapRequest(zoo, ReapSettings(preset: CommentPreset.none, transcriptLangs: ['orig'], advanced: {'chapters': false})))
        .toList();
    final reap = (events.last as ReapDone).reap;
    expect(reap.comments, isEmpty);
    expect(reap.chapters, isEmpty);
    expect(events.whereType<ReapProgress>().map((e) => e.stage), isNot(contains(ReapStage.comments)));
    expect(runner.calls.expand((a) => a), isNot(contains('--write-comments')));
  });

  test('reap failure arrives as a GleanerError stream error', () async {
    runner.answerFor = (args) => args.contains('--write-info-json') ? const RunResult(1, '', 'ERROR: [youtube] x: Video unavailable') : null;
    await expectLater(
      engine.reap(const ReapRequest(zoo)),
      emitsThrough(emitsError(isA<GleanerError>().having((e) => e.code, 'code', ErrorCode.unavailable))),
    );
    expect(engine.archive.read(), isEmpty);
    expect(runner.calls.where((a) => a.contains('--write-info-json')), hasLength(2));
  });

  test('rate limit on the subtitle run fails the reap so the queue backs off', () async {
    runner.answerFor = (args) =>
        args.contains('--load-info-json') ? const RunResult(1, '', 'ERROR: Unable to download video subtitles: HTTP Error 429: Too Many Requests') : null;
    await expectLater(
      engine.reap(const ReapRequest(zoo)),
      emitsThrough(emitsError(isA<GleanerError>().having((e) => e.code, 'code', ErrorCode.rateLimited))),
    );
    expect(runner.calls.where((a) => a.contains('--write-info-json')), hasLength(1));
  });

  test('cancel kills the process and removes the temp folder', () async {
    runner.hang = true;
    final sub = engine.reap(const ReapRequest(zoo)).listen((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(Directory('${root.path}/work').listSync(), hasLength(1));
    await sub.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(runner.kills, 1);
    expect(Directory('${root.path}/work').listSync(), isEmpty);
  });

  test('missing yt-dlp is engineBroken', () async {
    runner.failStart = true;
    await expectLater(engine.probe(zoo), throwsA(isA<GleanerError>().having((e) => e.code, 'code', ErrorCode.engineBroken)));
    final s = await engine.status();
    expect((s.ready, s.version), (false, 'unknown'));
  });

  test('status: bundled version read from yt-dlp once', () async {
    final s = await engine.status();
    expect((s.version, s.ready, s.previousVersion), ('2026.11.23', true, null));
    await engine.status();
    expect(runner.calls.where((a) => a.contains('--version')), hasLength(1));
  });

  test('recover removes reap folders left by a killed app, keeps the rest', () async {
    final stale = Directory('${root.path}/work/reap-123')..createSync(recursive: true);
    File('${stale.path}/r.info.json').writeAsStringSync('{}');
    final other = Directory('${root.path}/work/keep')..createSync();
    await engine.recover();
    expect(stale.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('recover with no work folder is fine', () async {
    await engine.recover();
    expect(runner.calls, isEmpty);
  });

  test('updateDue: first launch, then only after 30 days without a check', () {
    expect(engine.updateDue, isTrue);
    engine.store.write(EngineState(lastChecked: DateTime.utc(2026, 11, 20)));
    expect(engine.updateDue, isFalse);
    engine.store.write(EngineState(lastChecked: DateTime.utc(2026, 11, 1)));
    expect(engine.updateDue, isTrue);
  });

  test('probe waits for a running update', () async {
    final gate = Completer<void>();
    final store = EngineStore(Directory('${root.path}/data2'));
    final e = YtDlpEngine(
      runner: runner,
      config: const ArgsConfig(cacheDir: '/cache'),
      store: store,
      // The release check hangs until the gate opens, so the update keeps running.
      updater: Updater(http: _NoHttp(gate.future), store: store, target: _NoTarget(), smokeTest: (_) async => null),
      workDir: Directory('${root.path}/work2'),
    );
    final finished = e.update().last;
    await Future<void>.delayed(Duration.zero);
    var probed = false;
    final p = e.probe(zoo).then((_) => probed = true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(probed, isFalse);
    gate.complete();
    expect((await finished as UpdateFinished).outcome, UpdateOutcome.failed);
    await p;
    expect(probed, isTrue);
  });

  test('options are the registry specs', () {
    expect(engine.options.map((o) => o.id), ['chapters', 'translate_to', 'live_chat', 'sponsorblock']);
  });

  test('smoke test: version must match and the info call must parse', () async {
    const c = ArgsConfig(cacheDir: '/cache');
    expect(await smokeTest(runner, c, '2026.11.23'), isNull);
    expect(await smokeTest(runner, c, '2026.12.01'), contains('expected "2026.12.01"'));
    runner.answerFor = (args) => args.contains('-J') ? RunResult(0, jsonEncode({'id': 'x'}), '') : null;
    expect(await smokeTest(runner, c, '2026.11.23'), 'info JSON has no title');
  });
}

class _NoHttp implements Http {
  _NoHttp([this.wait]);
  final Future<void>? wait;
  @override
  Future<List<int>> get(Uri url, {void Function(double)? onProgress}) async {
    await wait;
    throw UnimplementedError();
  }
}

class _NoTarget implements InstallTarget {
  @override
  String get assetName => 'yt-dlp';
  @override
  Future<void> install(List<int> bytes, Directory dir) async {}
  @override
  Future<void> activate(Directory? dir) async {}
}
