import 'dart:convert';
import 'dart:io';

import 'package:gleaner_cli/src/call.dart';
import 'package:gleaner_cli/src/cli.dart';
import 'package:gleaner_cli/src/gleaner.dart';
import 'package:gleaner_cli/src/version.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:test/test.dart';

import 'fake.dart';

void main() {
  late FakeEngine engine;
  late List<int> out;
  late List<String> err;
  setUp(() => (engine, out, err) = (FakeEngine(), [], []));

  Future<int> run(List<String> args) => runWith(
      Shell(out: out.addAll, err: err.add, open: (_) => throw StateError('no engine in this test'))..engine = engine, args);
  String text() => utf8.decode(out);

  test('the version is the one in pubspec.yaml', () async {
    expect(File('pubspec.yaml').readAsStringSync(), matches('\nversion: $gleanerVersion\r?\n'));
    expect(await run(['--version']), Exit.ok);
    expect(text(), 'gleaner $gleanerVersion\n');
  });

  test('help goes to stdout with 0, and names every exit code', () async {
    expect(await run(['--help']), Exit.ok);
    expect(text(), allOf(contains('transcript'), contains('130 cancelled'), contains('13 cannot write')));
    expect(await run(['comments', '--help']), Exit.ok);
  });

  test('wrong arguments: 2, nothing on stdout, no engine call', () async {
    for (final args in [
      ['nope'],
      ['info'],
      ['info', video, video],
      ['info', video, '--nope'],
      ['comments', video, '--max', '0'],
      ['comments', video, '--max', 'many'],
      ['comments', video, '--sort', 'best'],
      ['transcript', video, '--lang', ','],
      ['info', video, '--timeout', '0'],
      ['list', channel, '--since', 'soon'],
      ['search', 'two', 'words'],
      ['status', 'x'],
      ['reap', video, '--format', 'pdf'],
    ]) {
      expect(await run(args), Exit.usage, reason: '$args');
    }
    expect([out, engine.reaps, engine.lists], [isEmpty, isEmpty, isEmpty]);
  });

  test('arguments become the request', () async {
    await run(['comments', video, '--max', 'all', '--replies', '2', '--sort', 'new']);
    final c = engine.reaps.single.settings;
    expect([c.limits.top, c.limits.repliesPer, c.transcriptLangs, c.advanced['comment_sort']], [null, 2, isEmpty, 'new']);
    await run(['reap', video, '--comments', 'light', '--lang', 'ar, fr', '--no-chapters', '--live-chat']);
    final r = engine.reaps.last.settings;
    expect([r.preset, r.transcriptLangs, r.advanced], [CommentPreset.light, ['ar', 'fr'], {'chapters': false, 'live_chat': true}]);
    await run(['list', channel, '--tab', 'live', '--max', '7', '--since', '2026-01-31', '--min-duration', '60']);
    final l = engine.lists.single;
    expect([l.tab, l.limit, l.since, l.minDuration, l.skipReaped], [CollectionTab.live, 7, DateTime.utc(2026, 1, 31), const Duration(minutes: 1), false]);
  });

  test('data on stdout, progress on stderr, Arabic as UTF-8', () async {
    expect(await run(['transcript', video]), Exit.ok);
    expect(text(), '[00:00] سطر رقم 0\n[00:05] سطر رقم 1\n[00:10] سطر رقم 2\n');
    expect(err, contains('reading the page'));
    err.clear();
    await run(['transcript', video, '--quiet']);
    expect(err, isEmpty);
  });

  test('titles cannot send commands to the terminal', () async {
    expect(await run(['list', channel, '--max', '1']), Exit.ok);
    expect(text(), 'https://example.com/0\t-\tVideo 0 [31m\n');
  });

  test('missing comments are never "no comments"', () async {
    expect(await run(['comments', video, '--max', '5']), Exit.ok);
    expect(err.last, startsWith('Comments: 5 of 6,412 (the limits'));
    engine
      ..available = 0
      ..warnings = [const ReapWarning(WarningCode.partialComments, '0')];
    expect(await run(['comments', video]), Exit.partial);
    expect(err.last, 'Comments: 0 of 6,412 (more exist but the platform did not hand them over)');
  });

  test('exit codes of failures', () async {
    const codes = {
      ErrorCode.unsupportedLink: 5,
      ErrorCode.unavailable: 6,
      ErrorCode.needsSignIn: 7,
      ErrorCode.rateLimited: 8,
      ErrorCode.network: 9,
      ErrorCode.engineBroken: 10,
      ErrorCode.unknown: 1,
      ErrorCode.cancelled: 130,
    };
    expect(codes.keys, containsAll(ErrorCode.values));
    for (final MapEntry(key: code, value: exit) in codes.entries) {
      engine.error = GleanerError(code, detail: 'yt-dlp says no');
      err.clear();
      expect(await run(['info', video]), exit);
      expect(err.join(), isNot(contains('yt-dlp')));
    }
    expect(await run(['info', video, '--verbose']), 130);
    expect(err.last, contains('yt-dlp says no'));
    engine.error = null;
    expect(await run(['info', 'not a link']), Exit.unsupportedLink);
    expect(await run(['info', channel]), Exit.unsupportedLink);
    expect(await run(['transcript', video, '--lang', 'orig', '--no-auto']), Exit.nothing);
  });

  test('time limit: a smaller read, marked; then 11', () async {
    engine.hangs = (r) => r.settings.limits.top != 20;
    expect(await run(['comments', video, '--timeout', '1']), Exit.partial);
    expect(err.join('\n'), allOf(contains('did not finish in time'), contains('20 of 6,412')));
    expect(engine.stopped, greaterThan(0));
    engine.hangs = (_) => true;
    expect(await run(['info', video, '--timeout', '1']), Exit.timedOut);
  });

  test('cancel stops the engine: 130', () async {
    engine.hangs = (_) => true;
    final shell = Shell(out: out.addAll, err: err.add, open: (_) => throw StateError(''))..engine = engine;
    final code = runWith(shell, ['info', video]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    shell.call.cancel();
    expect([await code, engine.stopped], [Exit.cancelled, 1]);
  });

  group('files', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('gleaner_cli_test'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('reap: file, folder, and never over another pack', () async {
      expect(await run(['reap', video, '-o', '${dir.path}/a.json']), Exit.ok);
      expect((jsonDecode(File('${dir.path}/a.json').readAsStringSync()) as Map)['format'], 'digital-gleaner-pack');
      await run(['reap', video, '-f', 'md', '-o', dir.path]);
      await run(['reap', video, '-f', 'md', '-o', dir.path]);
      final names = [for (final f in dir.listSync()) f.uri.pathSegments.last]..sort();
      expect(names, hasLength(3));
      expect(names.last, isNot(names[1]));
      expect(out, isEmpty);
      expect(await run(['reap', video, '-o', '${dir.path}/no/such/a.json']), Exit.cannotWrite);
    });

    test('reap: csv on stdout keeps its byte order mark', () async {
      await run(['reap', video, '-f', 'csv']);
      expect(out.take(3), [0xEF, 0xBB, 0xBF]);
    });
  });

  test('a limited list falls back to ten', () async {
    engine.listHangs = true;
    final got = await Gleaner(engine).list(const ListRequest(channel), Call(), limit: const Duration(milliseconds: 200));
    expect([got.value.entries.length, got.partial], [10, contains('first 10')]);
  });
}
