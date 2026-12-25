// The command line: arguments in, text or JSON on stdout, everything else on
// stderr, one exit code. Documented in docs/CLI-MCP.md.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/desktop.dart' show YtDlpEngine;

import 'call.dart';
import 'gleaner.dart';
import 'host.dart';
import 'mcp.dart';
import 'version.dart';
import 'view.dart';

/// Exit codes. Stable: scripts depend on them.
abstract final class Exit {
  static const ok = 0;
  static const failed = 1;
  static const usage = 2;

  /// Data was written, but something that was asked for is missing.
  static const partial = 3;

  /// The video is there, but it has no such text.
  static const nothing = 4;
  static const unsupportedLink = 5;
  static const unavailable = 6;
  static const needsSignIn = 7;
  static const rateLimited = 8;
  static const network = 9;
  static const engineBroken = 10;
  static const timedOut = 11;
  static const updateFailed = 12;
  static const cannotWrite = 13;
  static const cancelled = 130;
}

const _footer = '''

Data goes to stdout, progress and problems to stderr.

Exit codes:
  0 ok                      7 needs sign-in
  1 unexpected failure      8 rate limited, try later
  2 wrong arguments         9 no connection
  3 partial result written  10 engine does not start
  4 no such text            11 time limit reached
  5 not a usable link       12 update failed
  6 video unavailable       13 cannot write the file
  130 cancelled with Ctrl+C

Examples:
  gleaner transcript https://www.youtube.com/watch?v=jNQXAC9IVRw
  gleaner comments <video link> --max 200 --json
  gleaner reap <video link> --format md --output video.md
  gleaner list https://www.youtube.com/@jawed --max 20
  gleaner mcp       (server for Claude and other MCP clients)''';

int exitCodeFor(Object error) => switch (error) {
      UsageException() => Exit.usage,
      NotAVideo() => Exit.unsupportedLink,
      Stopped(:final timedOut) => timedOut ? Exit.timedOut : Exit.cancelled,
      FileSystemException() => Exit.cannotWrite,
      GleanerError(:final code) => switch (code) {
          ErrorCode.unsupportedLink => Exit.unsupportedLink,
          ErrorCode.unavailable => Exit.unavailable,
          ErrorCode.needsSignIn => Exit.needsSignIn,
          ErrorCode.rateLimited => Exit.rateLimited,
          ErrorCode.network => Exit.network,
          ErrorCode.engineBroken => Exit.engineBroken,
          ErrorCode.cancelled => Exit.cancelled,
          ErrorCode.unknown => Exit.failed,
        },
      _ => Exit.failed,
    };

/// Everything a command needs from outside. Tests replace the parts.
final class Shell {
  Shell({required this.out, required this.err, required this.open});

  final void Function(List<int> bytes) out;
  final void Function(String line) err;

  /// Starts the engine on first use.
  final Future<Host> Function(void Function(String detail)? onDiagnostic) open;

  /// Tests: an engine without a [Host].
  GleanerEngine? engine;
  late Call call;
  Host? host;
  bool quiet = false, verbose = false;

  Future<Gleaner> gleaner() async {
    if (engine case final e?) return Gleaner(e);
    host ??= await open(verbose ? (d) => err('[diagnostics] $d') : null);
    return Gleaner(host!.engine);
  }

  /// Text from the internet: no control characters, which a terminal would obey.
  void text(String s) => out(utf8.encode('${s.replaceAll(RegExp(r'[\x00-\x08\x0B-\x1F\x7F-\x9F]'), '')}\n'));

  void json(Object? v) => out(utf8.encode('${const JsonEncoder.withIndent('  ').convert(v)}\n'));
}

/// Runs one command line and returns the exit code.
Future<int> runGleaner(List<String> args) async {
  if (args.length == 1 && args.single == 'mcp') return serveMcp();
  final shell = Shell(
    out: stdout.add,
    err: stderr.writeln,
    open: (onDiagnostic) => Host.start(onDiagnostic: onDiagnostic),
  );
  // Bytes, not text: UTF-8 also where the console's own code page is another.
  stderr.encoding = utf8;
  unawaited(stdout.done.catchError((Object _) => exit(Exit.cannotWrite))); // the reader of a pipe went away
  var interrupts = 0;
  final signals = ProcessSignal.sigint.watch().listen((_) {
    if (interrupts++ > 0) exit(Exit.cancelled); // its processes end with it (job.dart)
    shell.call.cancel();
  });
  final code = await runWith(shell, args);
  await shell.host?.close();
  await signals.cancel();
  await stdout.flush();
  await stderr.flush();
  return code;
}

Future<int> runWith(Shell shell, List<String> args) async {
  var last = '';
  shell.call = Call(onProgress: (m) {
    if (!shell.quiet && m != last) shell.err(last = m);
  });
  final runner = _Runner(shell);
  try {
    return await runner.run(args) ?? Exit.ok;
  } on UsageException catch (e) {
    shell.err('${e.message}\n\n${e.usage}');
    return Exit.usage;
  } on FileSystemException catch (e) {
    shell.err('gleaner: ${e.message}: ${e.path}');
    return Exit.cannotWrite;
  } on Object catch (e) {
    if (shell.call.cancelled) {
      shell.err('gleaner: Cancelled.');
      return Exit.cancelled;
    }
    shell.err('gleaner: ${explain(e)}${e is NotAVideo ? ' Use "gleaner list".' : ''}');
    if (shell.verbose) shell.err('[diagnostics] ${e is GleanerError ? e.detail : e}');
    return exitCodeFor(e);
  }
}

final class _Runner extends CommandRunner<int> {
  _Runner(this.shell) : super('gleaner', 'Digital Gleaner $gleanerVersion: the public text of a video (details, transcript, comments).\nNo video, audio or image is ever downloaded.') {
    argParser.addFlag('version', negatable: false, help: 'Print the version.');
    [_Info.new, _Transcript.new, _Comments.new, _Reap.new, _List.new, _Search.new, _Status.new, _Update.new, _Mcp.new].map((c) => c(shell)).forEach(addCommand);
  }
  final Shell shell;

  @override
  String get usageFooter => _footer;

  @override
  void printUsage() => shell.text(usage);

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    if (topLevelResults.command case final c? when c.options.contains('quiet')) {
      shell.quiet = c.flag('quiet');
      shell.verbose = c.flag('verbose');
    }
    if (topLevelResults.flag('version')) {
      shell.text('gleaner $gleanerVersion');
      return Exit.ok;
    }
    return super.runCommand(topLevelResults);
  }
}

abstract base class _Command extends Command<int> {
  _Command(this.shell, this.name, this.description, {this.takes, bool json = true}) {
    argParser
      ..addFlag('quiet', abbr: 'q', negatable: false, help: 'No progress on stderr.')
      ..addFlag('verbose', abbr: 'v', negatable: false, help: 'Diagnostics on stderr: the real reasons.')
      ..addOption('timeout', valueHelp: 'seconds', help: 'Time limit. Near the end a smaller read is tried and marked as partial.\nDefault: none.');
    if (json) argParser.addFlag('json', negatable: false, help: 'JSON instead of text.');
  }
  final Shell shell;
  @override
  final String name;
  @override
  final String description;

  /// The one argument after the options, or null for none.
  final String? takes;

  @override
  void printUsage() => shell.text(usage);

  @override
  String get invocation => 'gleaner $name${takes == null ? '' : ' <$takes>'} [options]';

  ArgResults get args => argResults!;
  bool get asJson => args.flag('json');

  String get target {
    if (args.rest.length != 1) usageException(args.rest.isEmpty ? 'Missing: <$takes>.' : 'One <$takes> only. Put quotes around text with spaces.');
    return args.rest.single;
  }

  void noTarget() {
    if (args.rest.isNotEmpty) usageException('"$name" takes no arguments.');
  }

  Duration? get limit => _seconds('timeout');

  Duration? _seconds(String option) {
    final s = args.option(option);
    if (s == null) return null;
    final n = int.tryParse(s);
    if (n == null || n < 1) usageException('--$option needs a number of seconds.');
    return Duration(seconds: n);
  }

  /// A count, or null for "all".
  int? count(String option, {int min = 0, bool all = true}) {
    final s = args.option(option)!;
    if (all && s == 'all') return null;
    final n = int.tryParse(s);
    if (n == null || n < min) usageException('--$option needs a number from $min${all ? ' or "all"' : ''}.');
    return n;
  }

  List<String> get langs => [
        for (final l in args.option('lang')!.split(','))
          if (l.trim().isNotEmpty) l.trim(),
      ];

  /// Tells about missing parts on stderr; the exit code says it too.
  int finish(Got<Reap> got) {
    warningTexts(got).forEach(shell.err);
    const missing = {WarningCode.partialComments, WarningCode.noTranscript};
    return got.partial != null || got.value.warnings.any((w) => missing.contains(w.code)) ? Exit.partial : Exit.ok;
  }
}

const _noComments = CommentPreset.none;

final class _Info extends _Command {
  _Info(Shell s) : super(s, 'info', 'Details of one video: title, channel, counts, chapters, description, caption languages.', takes: 'video link');

  @override
  Future<int> run() async {
    final got = await (await _start()).reap(target, const ReapSettings(preset: _noComments, transcriptLangs: []), shell.call, limit: limit);
    final view = infoView(got.value);
    if (asJson) {
      shell.json(view);
    } else {
      for (final MapEntry(:key, :value) in view.entries) {
        switch (value) {
          case List<Map<String, Object?>>():
            shell.text('$key:\n${value.map((c) => '  ${c['start']} ${c['title']}').join('\n')}');
          case List():
            shell.text('$key: ${value.join(', ')}');
          default:
            shell.text('$key: ${key == 'description' ? '\n' : ''}$value');
        }
      }
    }
    return finish(got);
  }
}

extension on _Command {
  /// Arguments are checked before the engine starts.
  Future<Gleaner> _start() {
    if (takes != null) target;
    limit;
    return shell.gleaner();
  }
}

final class _Transcript extends _Command {
  _Transcript(Shell s) : super(s, 'transcript', 'Transcript with times, one "[mm:ss] text" line per caption.', takes: 'video link') {
    argParser
      ..addOption('lang', defaultsTo: 'orig', valueHelp: 'list', help: 'Languages, separated by commas. "orig" is the video\'s own language.')
      ..addFlag('auto', defaultsTo: true, help: 'Accept automatic captions when nobody wrote any.');
  }

  @override
  Future<int> run() async {
    if (langs.isEmpty) usageException('--lang needs a language.');
    final got = await (await _start()).reap(target, ReapSettings(preset: _noComments, transcriptLangs: langs), shell.call, limit: limit);
    final tracks = got.value.transcripts.where((t) => t.cues.isNotEmpty && (args.flag('auto') || t.kind == TranscriptKind.manual)).toList();
    if (asJson) {
      shell.json({
        ...videoView(got.value.video),
        'transcripts': [
          for (final t in tracks) {'lang': t.lang, 'kind': t.kind.name, 'lines': transcriptLines(t)},
        ],
        'warnings': warningTexts(got),
      });
    } else {
      for (final t in tracks) {
        if (tracks.length > 1) shell.text('# ${t.lang} (${t.kind.name})');
        shell.text(transcriptLines(t).join('\n'));
      }
    }
    final code = finish(got);
    if (tracks.isNotEmpty) {
      return got.value.warnings.any((w) => w.code == WarningCode.translationUnavailable) ? Exit.partial : code;
    }
    shell.err('No transcript to show.');
    return Exit.nothing;
  }
}

final class _Comments extends _Command {
  _Comments(Shell s) : super(s, 'comments', 'Comments with likes and replies. The last line on stderr says how many of how many were read.', takes: 'video link') {
    argParser
      ..addOption('max', defaultsTo: '100', valueHelp: 'n|all', help: 'Top-level comments.')
      ..addOption('replies', defaultsTo: '5', valueHelp: 'n|all', help: 'Replies under each comment.')
      ..addOption('sort', defaultsTo: 'top', allowed: ['top', 'new'], help: 'Order (YouTube only).');
  }

  @override
  Future<int> run() async {
    final limits = CommentLimits(top: count('max', min: 1), repliesPer: count('replies'));
    final got = await (await _start()).reap(target, commentSettings(limits, args.option('sort')!), shell.call, limit: limit);
    final reap = got.value, n = commentCount(reap);
    if (asJson) {
      shell.json({
        ...videoView(reap.video),
        'comments_read': n.text,
        'total_on_platform': n.total,
        'comments': [for (final c in reap.comments) commentView(c)],
        'warnings': warningTexts(got),
      });
    } else {
      for (final c in reap.comments) {
        _write(c, '');
      }
    }
    final code = finish(got);
    shell.err('Comments: ${n.text}');
    return n.read == 0 && code == Exit.ok ? Exit.nothing : code;
  }

  void _write(Comment c, String indent) {
    final about = [c.author ?? 'unknown', if (c.likes case final n?) '$n likes', if (c.isPinned) 'pinned'].join(' · ');
    shell.text('$indent$about\n${c.text.split('\n').map((l) => '$indent  $l').join('\n')}');
    for (final r in c.replies) {
      _write(r, '$indent    ');
    }
  }
}

ReapSettings commentSettings(CommentLimits limits, String sort) => ReapSettings(
      preset: CommentPreset.custom,
      customLimits: limits,
      transcriptLangs: const [],
      advanced: {if (sort == 'new') 'comment_sort': 'new'},
    );

/// The pack of [reap] in [format], ready to write.
List<int> packBytes(Reap reap, ExportFormat format, [PackExporter exporter = const GleanerPackExporter()]) {
  final pack = Pack(created: DateTime.now().toUtc(), appVersion: gleanerVersion, reaps: [reap]);
  return switch (format) {
    ExportFormat.json => utf8.encode(exporter.toJson(pack)),
    ExportFormat.markdown => utf8.encode(exporter.toMarkdown(pack)),
    ExportFormat.csv => exporter.toCsv(pack),
  };
}

const packFormats = {'json': ExportFormat.json, 'md': ExportFormat.markdown, 'csv': ExportFormat.csv};

/// Writes the pack into [folder] under its usual name, never over another file.
File savePack(Reap reap, ExportFormat format, String folder) {
  const exporter = GleanerPackExporter();
  final name = exporter.fileName(Pack(created: DateTime.now().toUtc(), appVersion: gleanerVersion, reaps: [reap]), format);
  final dot = name.lastIndexOf('.');
  Directory(folder).createSync(recursive: true);
  for (var n = 1;; n++) {
    final file = File('$folder${Platform.pathSeparator}${n == 1 ? name : '${name.substring(0, dot)} ($n)${name.substring(dot)}'}');
    if (file.existsSync()) continue;
    try {
      file.createSync(exclusive: true); // another copy may want the same name
    } on PathExistsException {
      continue;
    }
    return file..writeAsBytesSync(packBytes(reap, format), flush: true);
  }
}

final class _Reap extends _Command {
  _Reap(Shell s) : super(s, 'reap', 'Everything about one video as one pack, as the app exports it.', takes: 'video link', json: false) {
    argParser
      ..addOption('format', abbr: 'f', defaultsTo: 'json', allowed: packFormats.keys)
      ..addOption('output', abbr: 'o', valueHelp: 'file or folder', help: 'A file is replaced. In a folder the pack gets its own name.\nDefault: stdout.')
      ..addOption('comments', defaultsTo: 'standard', allowed: ['none', 'light', 'standard', 'full'], help: 'none; light: 100; standard: 1000 with 10 replies each; full: all.')
      ..addOption('lang', defaultsTo: 'orig,en', valueHelp: 'list', help: 'Transcript languages. "orig" is the video\'s own language.')
      ..addOption('translate-to', valueHelp: 'language', help: 'Add the automatic translation (YouTube).')
      ..addFlag('chapters', defaultsTo: true)
      ..addFlag('live-chat', negatable: false, help: 'Add the live chat replay (YouTube).')
      ..addFlag('sponsorblock', negatable: false, help: 'Add sponsor segments. Asks sponsor.ajay.app about the video.');
  }

  @override
  Future<int> run() async {
    final settings = ReapSettings(
      preset: CommentPreset.values.byName(args.option('comments')!),
      transcriptLangs: langs,
      advanced: {
        'chapters': args.flag('chapters'),
        'translate_to': ?args.option('translate-to'),
        if (args.flag('live-chat')) 'live_chat': true,
        if (args.flag('sponsorblock')) 'sponsorblock': true,
      },
    );
    final format = packFormats[args.option('format')]!;
    final got = await (await _start()).reap(target, settings, shell.call, limit: limit);
    final output = args.option('output');
    if (output == null) {
      shell.out(packBytes(got.value, format));
    } else {
      final file = FileSystemEntity.isDirectorySync(output) || output.endsWith('/') || output.endsWith(r'\')
          ? savePack(got.value, format, output)
          : (File(output)..writeAsBytesSync(packBytes(got.value, format), flush: true));
      shell.err('Saved: ${file.absolute.path}');
    }
    final code = finish(got);
    if (settings.preset != _noComments) shell.err('Comments: ${commentCount(got.value).text}');
    return code;
  }
}

abstract base class _Listing extends _Command {
  _Listing(super.shell, super.name, super.description, {super.takes});

  int show(Got<CollectionPage> got) {
    final page = got.value;
    if (asJson) {
      shell.json({...listView(page), 'videos': [for (final v in page.entries) videoView(v)], 'partial': ?got.partial});
    } else {
      for (final v in page.entries) {
        shell.text([v.url, if (v.duration case final d?) stamp(d) else '-', v.title.replaceAll(RegExp(r'\s+'), ' ')].join('\t'));
      }
    }
    if (got.partial case final p?) shell.err(p);
    if (page.entries.isEmpty) {
      shell.err('No videos to show.');
      return Exit.nothing;
    }
    return got.partial == null ? Exit.ok : Exit.partial;
  }
}

final class _List extends _Listing {
  _List(Shell s) : super(s, 'list', 'Videos of a channel, playlist or profile, newest first: link, length, title.', takes: 'link') {
    argParser
      ..addOption('max', defaultsTo: '50', valueHelp: 'n|all')
      ..addOption('tab', defaultsTo: 'videos', allowed: ['videos', 'shorts', 'live'], help: 'Part of a YouTube channel.')
      ..addOption('since', valueHelp: 'YYYY-MM-DD', help: 'Leave out older videos, where the list has dates.')
      ..addOption('min-duration', valueHelp: 'seconds')
      ..addOption('max-duration', valueHelp: 'seconds');
  }

  @override
  Future<int> run() async {
    final since = args.option('since');
    final date = since == null ? null : DateTime.tryParse('${since}T00:00:00Z');
    if (since != null && date == null) usageException('--since needs a date like 2026-01-31.');
    final request = ListRequest(
      target,
      tab: CollectionTab.values.byName(args.option('tab')!),
      limit: count('max', min: 1),
      since: date,
      minDuration: _seconds('min-duration'),
      maxDuration: _seconds('max-duration'),
      skipReaped: false,
    );
    return show(await (await _start()).list(request, shell.call, limit: limit));
  }
}

final class _Search extends _Listing {
  _Search(Shell s) : super(s, 'search', 'YouTube search: link, length, title.', takes: 'words') {
    argParser.addOption('max', defaultsTo: '10', valueHelp: 'n');
  }

  @override
  Future<int> run() async => show(await (await _start()).list(Gleaner.searchRequest(target, count('max', min: 1, all: false)!), shell.call, limit: limit));
}

final class _Status extends _Command {
  _Status(Shell s) : super(s, 'status', 'Whether the engine works, its versions and folders. No network.');

  @override
  Future<int> run() async {
    noTarget();
    final engine = (await _start()).engine;
    final s = await shell.call.step(limit, engine.status);
    final view = {
      'gleaner': gleanerVersion,
      'ready': s.ready,
      'engine': s.version,
      'parts': s.parts,
      'js_runtime': s.jsRuntimeOk ? 'ok' : s.jsRuntimeProblem,
      'previous_engine': s.previousVersion,
      'last_update_check': s.lastChecked?.toIso8601String(),
      'update_check_due': engine is YtDlpEngine ? engine.updateDue : null,
      'engine_folder': engineDir(),
      'data_folder': dataDir(),
      'pack_folder': packDir(),
    };
    asJson ? shell.json(view) : shell.text(view.entries.map((e) => '${e.key}: ${e.value is List ? (e.value! as List).join(', ') : e.value ?? '-'}').join('\n'));
    return s.ready ? Exit.ok : Exit.engineBroken;
  }
}

final class _Update extends _Command {
  _Update(Shell s) : super(s, 'update', 'Get the newest reading tools, test them, and keep the old ones if the test fails.\nPrograms that are running now are not disturbed.');

  @override
  Future<int> run() async {
    noTarget();
    await _start();
    final result = await shell.call.step(limit, () => shell.host!.update((p) => shell.call.progress('update: ${p.stage.name}')));
    final view = {'outcome': result.outcome.name, 'engine': result.version, 'detail': result.detail};
    asJson ? shell.json(view) : shell.text('${result.outcome.name}: ${result.version}');
    if (result.detail case final d?) shell.err(d);
    return result.outcome == UpdateOutcome.updated || result.outcome == UpdateOutcome.upToDate ? Exit.ok : Exit.updateFailed;
  }
}

final class _Mcp extends _Command {
  _Mcp(Shell s) : super(s, 'mcp', 'MCP server on stdin and stdout, for Claude and other clients. Started by the client.', json: false);

  @override
  Future<int> run() {
    noTarget();
    return serveMcp();
  }
}
