// GleanerEngine on top of yt-dlp. Platform free: the runner and the update
// target are injected (see create.dart), so tests use a fake runner.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:gleaner_core/gleaner_core.dart';

import 'args.dart';
import 'errors.dart';
import 'parse.dart';
import 'plan.dart';
import 'progress.dart';
import 'quick.dart' as quick;
import 'quickjs.dart';
import 'registry.dart';
import 'runner.dart';
import 'updater.dart';

/// Known public video used by the smoke test ("Me at the zoo").
const smokeVideo = 'https://www.youtube.com/watch?v=jNQXAC9IVRw';

/// Reaped ids, one `platform id` per line, for [ListRequest.skipReaped].
final class ReapArchive {
  ReapArchive(this.file);
  final File file;

  Set<String> read() => file.existsSync() ? file.readAsLinesSync().where((l) => l.isNotEmpty).toSet() : {};

  void add(String key) {
    if (read().contains(key)) return;
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('$key\n', mode: FileMode.append, flush: true);
  }
}

/// Smoke test for a freshly activated yt-dlp: right version, and a YouTube
/// info call that parses. Null = pass.
Future<String?> smokeTest(YtDlpRunner runner, ArgsConfig config, String expectedVersion) async {
  try {
    final v = await runner.run(versionArgs());
    final got = v.stdout.trim();
    if (v.exitCode != 0) return 'yt-dlp --version exit ${v.exitCode}: ${v.stderr.trim()}';
    if (got != expectedVersion) return 'version is "$got", expected "$expectedVersion"';
    final r = await runner.run([...config.base, '-J', '--skip-download', smokeVideo]);
    if (r.exitCode != 0) return mapFailure(r.exitCode, r.stderr).toString();
    final title = (jsonDecode(r.stdout) as Map)['title'];
    return title is String && title.isNotEmpty ? null : 'info JSON has no title';
  } on Object catch (e) {
    return '$e';
  }
}

final class YtDlpEngine implements GleanerEngine {
  YtDlpEngine({
    required this.runner,
    required this.config,
    required this.store,
    required this.updater,
    required this.workDir,
    List<OptionEntry>? registry,
    this.quickJs,
    this.http,
    DateTime Function()? clock,
  })  : registry = registry ?? optionRegistry,
        archive = ReapArchive(File('${store.root.path}/reaped.txt')),
        _clock = clock ?? DateTime.now;

  final YtDlpRunner runner;
  final ArgsConfig config;
  final EngineStore store;
  final Updater updater;

  /// Parent of the per-reap temp folders.
  final Directory workDir;
  final List<OptionEntry> registry;

  /// Windows JS runtime; null on Android (the library bundles QuickJS).
  final QuickJs? quickJs;

  /// Network for update() only. Null skips the QuickJS fetch.
  final Http? http;
  final ReapArchive archive;
  final DateTime Function() _clock;

  String? _versionFor; // active tag the cached version belongs to
  String? _version;

  /// Call once at start, before the first call: removes reap folders left by
  /// a killed app (HiOS kills background apps) and finishes a cut-off update.
  Future<void> recover() async {
    if (workDir.existsSync()) {
      for (final d in workDir.listSync().whereType<Directory>()) {
        if (d.uri.pathSegments.where((x) => x.isNotEmpty).last.startsWith('reap-')) {
          try {
            d.deleteSync(recursive: true);
          } on FileSystemException {
            // still locked; next start tries again
          }
        }
      }
    }
    if (await updater.recover()) _versionFor = null;
  }

  @override
  List<OptionSpec> get options => [for (final e in registry) e.spec];

  /// Runs to the end; failures become [GleanerError].
  Future<Map<String, Object?>> _json(List<String> args) async {
    final RunResult r;
    try {
      r = await runner.run(args);
    } on RunnerStartException catch (e) {
      throw GleanerError(ErrorCode.engineBroken, detail: e.message);
    }
    if (r.exitCode != 0) throw mapFailure(r.exitCode, r.stderr);
    try {
      return (jsonDecode(r.stdout) as Map).cast();
    } on Object catch (e) {
      throw GleanerError(ErrorCode.unknown, detail: 'bad JSON from yt-dlp: $e');
    }
  }

  @override
  VideoSummary? quickSummary(String url) => quick.quickSummary(url);

  @override
  Future<Probe> probe(String url) async {
    final trimmed = url.trim();
    if (Uri.tryParse(trimmed)?.hasScheme != true && !trimmed.startsWith('ytsearch')) {
      throw GleanerError(ErrorCode.unsupportedLink, detail: trimmed);
    }
    final j = await _json(probeArgs(config, trimmed));
    if (!isCollection(j)) return VideoProbe(videoSummary(j));
    final req = ListRequest(trimmed);
    final page = collectionPage(j, url: trimmed, tab: req.tab, limit: req.limit);
    return CollectionProbe(_filtered(page, req));
  }

  @override
  Future<CollectionPage> list(ListRequest request) async {
    final j = await _json(listArgs(config, request));
    return _filtered(collectionPage(j, url: request.url, tab: request.tab, limit: request.limit), request);
  }

  CollectionPage _filtered(CollectionPage p, ListRequest r) => CollectionPage(
        url: p.url,
        kind: p.kind,
        title: p.title,
        tab: p.tab,
        availableTabs: p.availableTabs,
        entries: filterEntries(p.entries, r, reaped: r.skipReaped ? archive.read() : const {}),
        hasMore: p.hasMore,
      );

  @override
  Stream<ReapEvent> reap(ReapRequest request) {
    late final StreamController<ReapEvent> out;
    RunHandle? current;
    var cancelled = false;
    final dir = Directory('${workDir.path}/reap-${_clock().microsecondsSinceEpoch}');

    void cleanUp() {
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may hold a file for a moment after kill; the next reap's
        // folder is new, and the OS temp cleaner removes leftovers.
      }
    }

    Future<RunResult> runStep(List<String> args, {void Function(String)? onLine}) async {
      final RunHandle h;
      try {
        h = await runner.start(args);
      } on RunnerStartException catch (e) {
        throw GleanerError(ErrorCode.engineBroken, detail: e.message);
      }
      current = h;
      final sub = onLine == null ? null : h.lines.listen(onLine);
      if (cancelled) await h.kill();
      final r = await h.result;
      await sub?.cancel();
      current = null;
      if (cancelled) throw const GleanerError(ErrorCode.cancelled);
      return r;
    }

    Future<void> body() async {
      dir.createSync(recursive: true);
      final s = request.settings;
      final limits = s.limits;
      out.add(const ReapProgress(ReapStage.info));

      final wanted = limits.top == null || limits.repliesPer == null ? null : limits.top! * (1 + limits.repliesPer!);
      var commentsSeen = false;
      int? commentTotal;
      final r1 = await runStep(extractArgs(config, request, dir.path, registry), onLine: (line) {
        if (limits.isNone) return;
        commentTotal = platformCommentTotal(line) ?? commentTotal;
        final p = commentProgress(line, wanted: wanted);
        if (p != null) {
          commentsSeen = true;
          out.add(p);
        }
      });
      final infoFile = File(infoJsonPath(dir.path));
      if (!infoFile.existsSync()) throw mapFailure(r1.exitCode == 0 ? 1 : r1.exitCode, r1.stderr);
      final info = (jsonDecode(infoFile.readAsStringSync()) as Map).cast<String, Object?>();
      final warnings = <ReapWarning>[];
      if (r1.exitCode != 0 && !limits.isNone) warnings.add(ReapWarning(WarningCode.partialComments, mapFailure(r1.exitCode, r1.stderr).detail));
      out.add(const ReapProgress(ReapStage.description));

      final plan = planTracks(info, s, registry);
      warnings.addAll(plan.warnings);
      final transcripts = <Transcript>[];
      var chat = <ChatMessage>[];
      if (plan.keys.isNotEmpty) {
        if (plan.transcripts.isNotEmpty) out.add(ReapProgress(ReapStage.transcript, done: 0, total: plan.transcripts.length));
        final r2 = await runStep(subtitleArgs(config, dir.path, plan.keys));
        if (r2.exitCode != 0) {
          final e = mapFailure(r2.exitCode, r2.stderr);
          if (e.code == ErrorCode.rateLimited || e.code == ErrorCode.network) throw e;
        }
        final names = info['subtitles'] is Map ? info['subtitles'] as Map : const {};
        for (final t in plan.transcripts) {
          final f = File('${dir.path}/r.${t.key}.vtt');
          if (!f.existsSync()) {
            warnings.add(ReapWarning(WarningCode.noTranscript, t.key));
            continue;
          }
          final tracks = names[t.key];
          final name = t.kind == TranscriptKind.manual && tracks is List && tracks.isNotEmpty && tracks.first is Map
              ? (tracks.first as Map)['name'] as String?
              : null;
          transcripts.add(Transcript(lang: t.lang, kind: t.kind, name: name, cues: parseVtt(f.readAsStringSync())));
          out.add(ReapProgress(ReapStage.transcript, done: transcripts.length, total: plan.transcripts.length));
        }
        if (plan.liveChatKey != null) {
          out.add(const ReapProgress(ReapStage.liveChat));
          final f = File('${dir.path}/r.live_chat.json');
          if (f.existsSync()) {
            chat = liveChat(f.readAsStringSync());
          } else {
            warnings.add(const ReapWarning(WarningCode.liveChatUnavailable));
          }
        }
      }

      var sponsor = <SponsorSegment>[];
      if (optionValue(registry, s.advanced, 'sponsorblock') == true) {
        out.add(const ReapProgress(ReapStage.extras));
        if (info.containsKey('sponsorblock_chapters')) {
          sponsor = sponsorSegments(info);
        } else {
          warnings.add(const ReapWarning(WarningCode.sponsorBlockFailed));
        }
      }

      final cw = commentsWarning(info, limits);
      if (cw != null) warnings.add(cw);
      if (!limits.isNone && !commentsSeen) out.add(ReapProgress(ReapStage.comments, done: 0, total: 0));

      final video = videoSummary(info, commentTotal: commentTotal);
      final reap = Reap(
        video: video,
        reapedAt: _clock().toUtc(),
        engineVersion: await _activeVersion() ?? 'unknown',
        request: s,
        description: info['description'] is String ? info['description'] as String : null,
        transcripts: transcripts,
        chapters: optionValue(registry, s.advanced, 'chapters') == true ? chapters(info) : const [],
        comments: limits.isNone ? const [] : buildCommentTree(flatComments(info), limits),
        liveChat: chat,
        sponsorSegments: sponsor,
        warnings: warnings,
      );
      archive.add(archiveKey(video.platform, video.id));
      out.add(const ReapProgress(ReapStage.done));
      out.add(ReapDone(reap));
    }

    out = StreamController<ReapEvent>(
      onListen: () {
        body().catchError((Object e) {
          if (cancelled) return;
          out.addError(e is GleanerError ? e : GleanerError(ErrorCode.unknown, detail: '$e'));
        }).whenComplete(() {
          cleanUp();
          if (!out.isClosed) out.close();
        });
      },
      onCancel: () async {
        cancelled = true;
        await current?.kill();
      },
    );
    return out.stream;
  }

  Future<String?> _activeVersion() async {
    final active = store.read().active;
    if (active != bundled) return active;
    if (_versionFor == active && _version != null) return _version;
    try {
      final r = await runner.run(versionArgs());
      _version = r.exitCode == 0 ? r.stdout.trim() : null;
    } on RunnerStartException {
      _version = null;
    }
    _versionFor = active;
    return _version;
  }

  @override
  Future<EngineStatus> status() async {
    final s = store.read();
    final v = await _activeVersion();
    return EngineStatus(
      version: v ?? 'unknown',
      ready: v != null && s.lastSmokeTestOk != false,
      previousVersion: s.previous,
      lastChecked: s.lastChecked,
      lastSmokeTestOk: s.lastSmokeTestOk,
      jsRuntimeOk: jsRuntimeOk,
      jsRuntimeProblem: jsRuntimeOk ? null : jsRuntimeProblem,
    );
  }

  /// False when the Windows build runs without a verified qjs.exe. YouTube
  /// then works degraded. Reported in [status].
  bool get jsRuntimeOk => quickJs == null || quickJs!.path != null;
  String? get jsRuntimeProblem => quickJs?.problem;

  /// User action: fetch a missing qjs.exe (pinned, verified) first, so the
  /// smoke test runs with a JS runtime, then update yt-dlp.
  @override
  Stream<UpdateEvent> update() async* {
    String? jsProblem;
    final q = quickJs, h = http;
    if (q != null && h != null && q.path == null) {
      yield const UpdateProgress(UpdateStage.downloading);
      jsProblem = await q.fetch(h);
    }
    await for (final e in updater.update()) {
      if (e is UpdateFinished) {
        _versionFor = null;
        yield jsProblem == null ? e : UpdateFinished(e.outcome, e.version, [e.detail, 'JS runtime: $jsProblem'].nonNulls.join('; '));
      } else {
        yield e;
      }
    }
  }

  /// Diagnostics "roll back": switch to the kept previous version.
  Future<EngineStatus> rollBack() async {
    await updater.rollBack();
    _versionFor = null;
    return status();
  }
}
