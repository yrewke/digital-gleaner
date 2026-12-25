// Runtime updater for yt-dlp and the reader, same logic on Android and Windows:
// check latest release -> download asset + SHA2-256SUMS -> verify -> install
// into versions/<tag> -> activate -> smoke test -> keep or roll back.
// Platform differences live in [InstallTarget].

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:gleaner_core/gleaner_core.dart';

/// `bundled` = the copy shipped with the app.
const bundled = 'bundled';

final class EngineState {
  const EngineState({this.active = bundled, this.previous, this.lastChecked, this.lastSmokeTestOk});

  /// Active version tag or [bundled].
  final String active;
  final String? previous;
  final DateTime? lastChecked;
  final bool? lastSmokeTestOk;

  EngineState copyWith({String? active, String? previous, DateTime? lastChecked, bool? lastSmokeTestOk}) => EngineState(
        active: active ?? this.active,
        previous: previous ?? this.previous,
        lastChecked: lastChecked ?? this.lastChecked,
        lastSmokeTestOk: lastSmokeTestOk ?? this.lastSmokeTestOk,
      );

  Map<String, Object?> toJson() => {
        'active': active,
        'previous': previous,
        'lastChecked': lastChecked?.toIso8601String(),
        'lastSmokeTestOk': lastSmokeTestOk,
      };

  factory EngineState.fromJson(Map<String, Object?> j) => EngineState(
        active: j['active'] as String? ?? bundled,
        previous: j['previous'] as String?,
        lastChecked: DateTime.tryParse(j['lastChecked'] as String? ?? ''),
        lastSmokeTestOk: j['lastSmokeTestOk'] as bool?,
      );
}

/// Deletes [dir] unless it is in use, so a program that runs from it never
/// loses half its files. Returns false when the folder stays. On Windows a
/// running program cannot be opened for writing, and a folder with an open file
/// cannot be renamed; other systems keep deleted files alive by themselves.
bool deleteIfUnused(Directory dir) {
  final Directory gone;
  try {
    for (final f in dir.listSync().whereType<File>()) {
      if (Platform.isWindows && f.path.endsWith('.exe')) f.openSync(mode: FileMode.append).closeSync();
    }
    gone = dir.renameSync('${dir.path}.old');
  } on FileSystemException {
    return !dir.existsSync();
  }
  try {
    gone.deleteSync(recursive: true);
  } on FileSystemException {
    // Out of the way already; the next prune removes the rest.
  }
  return true;
}

/// Engine data folder: `state.json` and `versions/<tag>/`.
final class EngineStore {
  EngineStore(this.root);
  final Directory root;

  File get _file => File('${root.path}/state.json');
  Directory versionDir(String tag) => Directory('${root.path}/versions/$tag');

  /// The new version while its smoke test runs. Not saved: after a crash the
  /// recorded active version counts again.
  String? trial;

  /// The version a run started now must use.
  String get running => trial ?? read().active;

  /// Marks an install in progress. If the app is killed (HiOS does this)
  /// between activating a new yt-dlp and recording the result, the marker
  /// tells [Updater.recover] to switch back to the recorded active version.
  File get _pending => File('${root.path}/pending');
  String? get pending => _pending.existsSync() ? _pending.readAsStringSync().trim() : null;
  set pending(String? tag) {
    if (tag == null) {
      if (_pending.existsSync()) _pending.deleteSync();
    } else {
      root.createSync(recursive: true);
      _pending.writeAsStringSync(tag, flush: true);
    }
  }

  EngineState read() {
    try {
      return EngineState.fromJson((jsonDecode(_file.readAsStringSync()) as Map).cast());
    } on Object {
      return const EngineState(); // missing or corrupt: fall back to bundled
    }
  }

  void write(EngineState s) {
    root.createSync(recursive: true);
    final tmp = File('${_file.path}.tmp')..writeAsStringSync(jsonEncode(s.toJson()));
    for (var tries = 5;; tries--) {
      try {
        tmp.renameSync(_file.path); // atomic replace
        return;
      } on FileSystemException {
        // Windows refuses while another program reads the file: a moment.
        if (tries == 0) rethrow;
        sleep(const Duration(milliseconds: 50));
      }
    }
  }

  /// Deletes every version folder except [keep] and those still running.
  void prune(Set<String> keep) {
    final dir = Directory('${root.path}/versions');
    if (!dir.existsSync()) return;
    for (final d in dir.listSync().whereType<Directory>()) {
      if (!keep.contains(d.uri.pathSegments.where((s) => s.isNotEmpty).last)) deleteIfUnused(d);
    }
  }
}

abstract interface class Http {
  Future<List<int>> get(Uri url, {void Function(double fraction)? onProgress});
}

/// What differs per platform.
abstract interface class InstallTarget {
  /// Release asset name: `yt-dlp` (Android zipapp) or `yt-dlp_win.zip`.
  String get assetName;

  /// Put the verified asset into [dir] (empty, created by the updater).
  Future<void> install(List<int> bytes, Directory dir);

  /// Make [dir] the yt-dlp the runner uses. Null = the bundled one.
  Future<void> activate(Directory? dir);
}

final class Release {
  const Release(this.tag, this.asset, this.sums);
  final String tag;
  final Uri asset;
  final Uri sums;
}

const latestReleaseApi = 'https://api.github.com/repos/yt-dlp/yt-dlp/releases/latest';

Release parseRelease(Map<String, Object?> j, String assetName) {
  Uri? find(String name) {
    for (final a in (j['assets'] as List? ?? const [])) {
      if (a is Map && a['name'] == name) return Uri.parse(a['browser_download_url'] as String);
    }
    return null;
  }

  final tag = j['tag_name'];
  final asset = find(assetName);
  final sums = find('SHA2-256SUMS');
  if (tag is! String || asset == null || sums == null) {
    throw const FormatException('release has no tag, asset or SHA2-256SUMS');
  }
  return Release(tag, asset, sums);
}

/// Expected hash for [assetName] from a `SHA2-256SUMS` file, or null.
String? expectedSha256(String sums, String assetName) {
  for (final line in const LineSplitter().convert(sums)) {
    final m = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+?)\s*$').firstMatch(line);
    if (m != null && m[2] == assetName) return m[1]!.toLowerCase();
  }
  return null;
}

final class Updater {
  Updater({required this.http, required this.store, required this.target, required this.smokeTest, this.releaseApi = latestReleaseApi, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Http http;
  final EngineStore store;
  final InstallTarget target;

  /// Answers like GitHub's "latest release". Null when this part has no update
  /// source yet: [update] then has nothing to do.
  final String? releaseApi;

  /// Runs against the active yt-dlp. Returns null on pass, else the reason.
  final Future<String?> Function(String expectedVersion) smokeTest;
  final DateTime Function() _clock;

  Directory? _dirOf(String tag) => tag == bundled ? null : store.versionDir(tag);

  Stream<UpdateEvent> update() async* {
    var state = store.read();
    final source = releaseApi;
    if (source == null) {
      yield UpdateFinished(UpdateOutcome.upToDate, state.active);
      return;
    }
    yield const UpdateProgress(UpdateStage.checking);
    final Release release;
    try {
      final body = await http.get(Uri.parse(source));
      release = parseRelease((jsonDecode(utf8.decode(body)) as Map).cast(), target.assetName);
    } on Object catch (e) {
      yield UpdateFinished(UpdateOutcome.failed, state.active, 'check failed: $e');
      return;
    }
    state = state.copyWith(lastChecked: _clock().toUtc());
    store.write(state);
    if (release.tag == state.active) {
      yield UpdateFinished(UpdateOutcome.upToDate, state.active);
      return;
    }

    final List<int> bytes;
    final String? want;
    try {
      yield const UpdateProgress(UpdateStage.downloading, 0);
      want = expectedSha256(utf8.decode(await http.get(release.sums)), target.assetName);
      bytes = await http.get(release.asset);
      yield const UpdateProgress(UpdateStage.downloading, 1);
    } on Object catch (e) {
      yield UpdateFinished(UpdateOutcome.failed, state.active, 'download failed: $e');
      return;
    }

    yield const UpdateProgress(UpdateStage.verifying);
    final got = sha256.convert(bytes).toString();
    if (want == null || got != want) {
      yield UpdateFinished(UpdateOutcome.failed, state.active, 'SHA-256 mismatch: want $want, got $got');
      return;
    }

    final dir = store.versionDir(release.tag);
    store.pending = release.tag;
    try {
      if (dir.existsSync() && !deleteIfUnused(dir)) throw FileSystemException('this version is in use, try again later', dir.path);
      dir.createSync(recursive: true);
      await target.install(bytes, dir);
      store.trial = release.tag;
      await target.activate(dir);
    } on Object catch (e) {
      await _restore(state.active);
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      store.pending = null;
      yield UpdateFinished(UpdateOutcome.failed, state.active, 'install failed: $e');
      return;
    }

    yield const UpdateProgress(UpdateStage.smokeTest);
    final problem = await smokeTest(release.tag);
    if (problem != null) {
      await _restore(state.active);
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      store.pending = null;
      yield UpdateFinished(UpdateOutcome.rolledBack, state.active, 'smoke test failed: $problem');
      return;
    }

    final next = EngineState(active: release.tag, previous: state.active, lastChecked: state.lastChecked, lastSmokeTestOk: true);
    store.write(next);
    store.trial = null;
    store.pending = null;
    store.prune({next.active, ?next.previous});
    yield UpdateFinished(UpdateOutcome.updated, next.active);
  }

  /// Switch back to the previous version, e.g. from diagnostics after the
  /// active one starts failing. Returns the new state, or null if none kept.
  Future<EngineState?> rollBack() async {
    final s = store.read();
    if (s.previous == null) return null;
    await target.activate(_dirOf(s.previous!));
    final next = EngineState(active: s.previous!, previous: s.active, lastChecked: s.lastChecked);
    store.write(next);
    return next;
  }

  /// Call once at start, before any yt-dlp run: finishes an install that
  /// was cut off by switching back to the recorded active version.
  /// Returns true when it had to recover.
  Future<bool> recover() async {
    final tag = store.pending;
    if (tag == null) return false;
    final s = store.read();
    await _restore(s.active);
    if (tag != s.active && tag != s.previous) {
      final dir = store.versionDir(tag);
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
    store.pending = null;
    return true;
  }

  Future<void> _restore(String tag) async {
    store.trial = null;
    try {
      await target.activate(_dirOf(tag));
    } on Object {
      await target.activate(null); // last resort: bundled
    }
  }
}

/// dart:io HTTP with redirects (GitHub release assets redirect to a CDN).
final class IoHttp implements Http {
  @override
  Future<List<int>> get(Uri url, {void Function(double fraction)? onProgress}) async {
    final client = HttpClient()..userAgent = 'digital-gleaner';
    try {
      final req = await client.getUrl(url);
      if (url.host == 'api.github.com') req.headers.set('Accept', 'application/vnd.github+json');
      final res = await req.close();
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}', uri: url);
      final out = BytesBuilder(copy: false);
      await for (final chunk in res) {
        out.add(chunk);
        if (onProgress != null && res.contentLength > 0) onProgress(out.length / res.contentLength);
      }
      return out.takeBytes();
    } finally {
      client.close(force: true);
    }
  }
}
