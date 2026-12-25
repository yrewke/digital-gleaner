// GleanerEngine: one engine, several readers inside it (D-039). yt-dlp reads
// every platform; TikTok videos go to their own reader first and fall back to
// yt-dlp. Callers never learn which one ran. Platform free: runners and update
// targets are injected (see create.dart), so tests use fake runners.

import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:gleaner_core/gleaner_core.dart';

import 'args.dart';
import 'errors.dart';
import 'parse.dart';
import 'plan.dart';
import 'progress.dart';
import 'quick.dart' as quick;
import 'quickjs.dart';
import 'reader.dart';
import 'registry.dart';
import 'runner.dart';
import 'updater.dart';

/// Known public video used by the smoke test ("Me at the zoo").
const smokeVideo = 'https://www.youtube.com/watch?v=jNQXAC9IVRw';

// A JS retry cannot fix these; retrying only doubles the wait.
bool _canRetryWithJs(GleanerError error) => !const {
      ErrorCode.rateLimited,
      ErrorCode.cancelled,
      ErrorCode.network,
      ErrorCode.unsupportedLink,
    }.contains(error.code);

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
    // The no-JS path is what reaps use first, and it is fast on Android.
    final r = await runner.run([...config.forText(noJs: true), ...youtubeArgs(const [], noJs: true), '-J', '--skip-download', smokeVideo]);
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
    this.reader,
    this.readerUpdater,
    this.onDiagnostic,
    this.checkPlaceholder = false,
    File? archive,
    DateTime Function()? clock,
  })  : registry = registry ?? optionRegistry,
        archive = ReapArchive(archive ?? File('${store.root.path}/reaped.txt')),
        _clock = clock ?? DateTime.now;

  final YtDlpRunner runner;

  /// TikTok videos. Null: yt-dlp reads them too.
  final YtDlpRunner? reader;
  final Updater? readerUpdater;

  /// For a YouTube video that is private, removed or restricted, the JS-free call
  /// succeeds with a made-up title and nothing else. True: ask again with JS,
  /// which gives the real reason. The app does not set it yet (D-044).
  final bool checkPlaceholder;

  void _refusePlaceholder(Map<String, Object?> info) {
    if (checkPlaceholder && info['title'] == 'youtube video #${info['id']}') {
      throw const GleanerError(ErrorCode.unknown, detail: 'only a placeholder title from JS-free extraction');
    }
  }

  /// Real reasons behind a silent fallback or a warning, for diagnostics.
  final void Function(String detail)? onDiagnostic;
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
  String? _readerVersion;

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
    await readerUpdater?.recover();
  }

  @override
  List<OptionSpec> get options => [for (final e in registry) e.spec];

  /// Runs to the end; failures become [GleanerError].
  Future<Map<String, Object?>> _json(List<String> args, [YtDlpRunner? by]) async {
    final RunResult r;
    try {
      r = await (by ?? runner).run(args);
    } on RunnerStartException catch (e) {
      throw GleanerError(ErrorCode.engineBroken, detail: e.message);
    }
    if (r.exitCode != 0) throw mapFailure(r.exitCode, r.stderr);
    try {
      return (jsonDecode(r.stdout) as Map).cast();
    } on Object catch (e) {
      throw GleanerError(ErrorCode.unknown, detail: 'bad JSON: $e');
    }
  }

  YtDlpRunner? _readerFor(String url) => quick.isTikTokVideo(url) ? reader : null;

  void _fellBack(Object error) => onDiagnostic?.call('$readerName failed, yt-dlp takes over: ${error is GleanerError ? error.detail : error}');

  @override
  VideoSummary? quickSummary(String url) => quick.quickSummary(url);

  @override
  Future<Probe> probe(String url) async {
    await _updating;
    final trimmed = url.trim();
    if (Uri.tryParse(trimmed)?.hasScheme != true && !trimmed.startsWith('ytsearch')) {
      throw GleanerError(ErrorCode.unsupportedLink, detail: trimmed);
    }
    if (_readerFor(trimmed) case final reader?) {
      try {
        return VideoProbe(videoSummary(await _json(readerProbeArgs(trimmed), reader)));
      } on Object catch (e) {
        _fellBack(e);
      }
    }
    final noJs = quick.isYouTube(trimmed);
    Map<String, Object?> j;
    try {
      j = await _json(probeArgs(config, trimmed, noJs: noJs));
      if (noJs) _refusePlaceholder(j);
    } on GleanerError catch (e) {
      if (!noJs || !_canRetryWithJs(e)) rethrow;
      j = await _json(probeArgs(config, trimmed));
    }
    if (!isCollection(j)) return VideoProbe(videoSummary(j));
    final req = ListRequest(trimmed);
    final page = collectionPage(j, url: trimmed, tab: req.tab, limit: req.limit);
    return CollectionProbe(_filtered(page, req));
  }

  @override
  Future<CollectionPage> list(ListRequest request) async {
    await _updating;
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
        followerCount: p.followerCount,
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

    Future<RunResult> runStep(List<String> args, {void Function(String)? onLine, YtDlpRunner? by}) async {
      final RunHandle h;
      try {
        h = await (by ?? runner).start(args);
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
      await _updating; // an automatic update runs first (D-034)
      dir.createSync(recursive: true);
      final s = request.settings;
      final limits = s.limits;
      out.add(const ReapProgress(ReapStage.info));

      final wanted = limits.top == null || limits.repliesPer == null ? null : limits.top! * (1 + limits.repliesPer!);
      var commentsSeen = false;
      int? commentTotal;
      void onLine(String line) {
        if (limits.isNone) return;
        commentTotal = platformCommentTotal(line) ?? commentTotal;
        final p = commentProgress(line, wanted: wanted);
        if (p != null) {
          commentsSeen = true;
          out.add(p);
        }
      }

      if (_readerFor(request.url) case final reader?) {
        try {
          final run = await runStep(readerReapArgs(request, dir.path), onLine: onLine, by: reader);
          if (run.exitCode != 0) throw mapFailure(run.exitCode, run.stderr);
          final (:reap, :problems) = readerReap(
            (jsonDecode(File(infoJsonPath(dir.path)).readAsStringSync()) as Map).cast(),
            s,
            reapedAt: _clock().toUtc(),
            vtt: (lang) => File('${dir.path}/r.$lang.vtt').readAsStringSync(),
            registry: registry,
          );
          problems.forEach(onDiagnostic ?? (_) {});
          out.add(const ReapProgress(ReapStage.description));
          if (reap.transcripts.isNotEmpty) {
            out.add(ReapProgress(ReapStage.transcript, done: reap.transcripts.length, total: reap.transcripts.length));
          }
          if (!limits.isNone && !commentsSeen) out.add(const ReapProgress(ReapStage.comments, done: 0, total: 0));
          archive.add(archiveKey(reap.video.platform, reap.video.id));
          out.add(const ReapProgress(ReapStage.done));
          out.add(ReapDone(reap));
          return;
        } on Object catch (e) {
          if (cancelled) rethrow;
          _fellBack(e);
          dir.deleteSync(recursive: true);
          dir.createSync();
          commentTotal = null;
          commentsSeen = false;
        }
      }

      final isYouTube = quick.isYouTube(request.url);
      var noJs = isYouTube;
      late Map<String, Object?> info;
      final warnings = <ReapWarning>[];
      final transcripts = <Transcript>[];
      var chat = <ChatMessage>[];

      Future<void> extractText() async {
        final infoFile = File(infoJsonPath(dir.path));
        final r1 = await runStep(extractArgs(config, request, dir.path, registry, noJs: noJs), onLine: onLine);
        if (r1.exitCode != 0 || !infoFile.existsSync()) {
          final error = mapFailure(r1.exitCode == 0 ? 1 : r1.exitCode, r1.stderr);
          if (noJs || !infoFile.existsSync() || error.code == ErrorCode.rateLimited) throw error;
          if (!limits.isNone) warnings.add(ReapWarning(WarningCode.partialComments, error.detail));
        }
        try {
          info = (jsonDecode(infoFile.readAsStringSync()) as Map).cast<String, Object?>();
        } on Object catch (e) {
          throw GleanerError(ErrorCode.unknown, detail: 'bad info JSON from yt-dlp: $e');
        }

        if (noJs) _refusePlaceholder(info);

        final plan = planTracks(info, s, registry);
        // Retry with JS only when the no-JS info says text exists but it did
        // not arrive. Track lists match between both paths (checked
        // 2026-12-04), so an unlisted track or zero comments needs no retry.
        // yt-dlp overwrites comment_count with the fetched count (0 here), so
        // the platform total from the progress lines decides; comment_count
        // is only the fallback when no progress line arrived.
        final commentCount = commentTotal ?? info['comment_count'];
        if (noJs && !limits.isNone && flatComments(info).isEmpty && commentCount is num && commentCount > 0) {
          throw const GleanerError(ErrorCode.unknown, detail: 'YouTube comments missing from JS-free extraction');
        }
        out.add(const ReapProgress(ReapStage.description));
        warnings.addAll(plan.warnings);
        if (plan.keys.isNotEmpty) {
          if (plan.transcripts.isNotEmpty) out.add(ReapProgress(ReapStage.transcript, done: 0, total: plan.transcripts.length));
          final r2 = await runStep(subtitleArgs(config, dir.path, plan.keys, noJs: noJs));
          if (r2.exitCode != 0) {
            final e = mapFailure(r2.exitCode, r2.stderr);
            if (noJs || e.code == ErrorCode.rateLimited || e.code == ErrorCode.network) throw e;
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
        if (noJs && plan.transcripts.isNotEmpty && !transcripts.any((t) => t.cues.isNotEmpty)) {
          throw const GleanerError(ErrorCode.unknown, detail: 'YouTube captions empty after JS-free extraction');
        }
      }

      try {
        await extractText();
      } on GleanerError catch (e) {
        if (!noJs || !_canRetryWithJs(e) || cancelled) rethrow;
        noJs = false;
        dir.deleteSync(recursive: true);
        dir.createSync();
        commentTotal = null;
        commentsSeen = false;
        warnings.clear();
        transcripts.clear();
        chat = [];
        await extractText();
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

      final cw = commentsWarning(info, limits, readable: !quick.isTikTokVideo(request.url));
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
        extras: videoExtras(info),
      );
      archive.add(archiveKey(video.platform, video.id));
      if (isYouTube) {
        developer.log(noJs ? 'YouTube reap completed without JS' : 'YouTube reap completed after JS retry', name: 'gleaner_engine');
      }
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

  /// The reader's version, or null when there is none or it does not start.
  Future<String?> _activeReaderVersion() async {
    if (reader == null) return null;
    try {
      final r = await reader!.run(const ['--version']);
      return r.exitCode == 0 ? r.stdout.trim() : null;
    } on RunnerStartException {
      return null;
    }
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
    if (reader != null) _readerVersion ??= await _activeReaderVersion();
    return EngineStatus(
      version: v ?? 'unknown',
      ready: v != null && s.lastSmokeTestOk != false,
      previousVersion: s.previous,
      lastChecked: s.lastChecked,
      lastSmokeTestOk: s.lastSmokeTestOk,
      jsRuntimeOk: jsRuntimeOk,
      jsRuntimeProblem: jsRuntimeOk ? null : jsRuntimeProblem,
      parts: [
        'yt-dlp ${v ?? 'does not start'}',
        if (reader != null) '$readerName ${_readerVersion ?? 'does not start'}',
      ],
    );
  }

  /// Whether Android's QuickJS or a Windows runtime is available.
  bool get jsRuntimeOk => config.denoPath != null || quickJs == null || quickJs!.path != null;
  String? get jsRuntimeProblem => quickJs?.problem;

  /// Automatic update (D-034): on first launch, then when the last
  /// successful check is older than this. The app starts [update] when
  /// [updateDue]; probe, list and reap wait for a running update.
  static const autoUpdateEvery = Duration(days: 30);

  bool get updateDue {
    final checked = store.read().lastChecked;
    return checked == null || _clock().toUtc().difference(checked) > autoUpdateEvery;
  }

  Future<void>? _updating;

  /// User action or automatic (see [updateDue]): fetch a missing qjs.exe
  /// (pinned, verified) first, then update yt-dlp and the reader. One result
  /// for all of them: a failure wins over "updated", which wins over "up to date".
  @override
  Stream<UpdateEvent> update() async* {
    final done = Completer<void>();
    _updating = done.future;
    try {
      String? jsProblem;
      final q = quickJs, h = http;
      if (q != null && h != null && !jsRuntimeOk) {
        yield const UpdateProgress(UpdateStage.downloading);
        jsProblem = await q.fetch(h);
      }
      final done = <UpdateFinished>[];
      for (final u in [updater, ?readerUpdater]) {
        await for (final e in u.update()) {
          if (e is UpdateFinished) {
            done.add(e);
          } else {
            yield e;
          }
        }
      }
      _versionFor = null;
      _readerVersion = null;
      const worstFirst = [UpdateOutcome.failed, UpdateOutcome.rolledBack, UpdateOutcome.updated, UpdateOutcome.upToDate];
      final details = [
        for (final (i, e) in done.indexed)
          if (e.detail case final d?) i == 0 ? d : '$readerName: $d',
        if (jsProblem != null) 'JS runtime: $jsProblem',
      ];
      yield UpdateFinished(
        worstFirst.firstWhere((o) => done.any((e) => e.outcome == o)),
        done.first.version,
        details.isEmpty ? null : details.join('; '),
      );
    } finally {
      _updating = null;
      done.complete();
    }
  }

  /// Diagnostics "roll back": switch to the kept previous version.
  Future<EngineStatus> rollBack() async {
    await updater.rollBack();
    await readerUpdater?.rollBack();
    _versionFor = null;
    _readerVersion = null;
    return status();
  }
}
