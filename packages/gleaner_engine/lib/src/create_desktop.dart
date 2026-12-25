// Wiring for desktop, and the parts Android shares. Pure Dart: the command
// line program (packages/gleaner_cli) builds the same engine without Flutter.

import 'dart:io';

import 'package:crypto/crypto.dart';

import 'args.dart';
import 'desktop.dart';
import 'engine.dart';
import 'pins.dart';
import 'python.dart';
import 'quickjs.dart';
import 'reader.dart';
import 'runner.dart';
import 'updater.dart';

/// Where reader updates come from. No release exists yet (D-042), so the update
/// button checks yt-dlp only. To turn it on, set this to an address that
/// answers like GitHub's "latest release", with [readerAsset] and SHA2-256SUMS.
const String? readerReleaseApi = null;

/// The desktop engine. Folders as in `createEngine`. Call `recover()` on it
/// before the first use, unless another program may be updating [dataDir] now.
///
/// [privateDir] is for programs that run several times at once: reap folders
/// and the list of reaped ids then live there, not in places every instance
/// shares. [guard] takes charge of every process a call starts. For
/// [checkPlaceholder] see [YtDlpEngine].
Future<YtDlpEngine> createDesktopEngine({
  required String dataDir,
  required String bundledYtDlp,
  Directory? privateDir,
  ProcessGuard? guard,
  bool checkPlaceholder = false,
  void Function(String detail)? onDiagnostic,
}) async {
  final store = EngineStore(Directory('$dataDir/engine'));
  final engineDir = File(bundledYtDlp).absolute.parent.path;
  final denoPath = await _findDeno(engineDir, File('$dataDir/engine/deno.ok'));
  final quickJs = QuickJs(
    shipped: '$engineDir/$quickJsFileName',
    cacheDir: Directory('$dataDir/engine/quickjs'),
  )..locate();
  String exe() {
    final active = store.running;
    return active == bundled ? bundledYtDlp : WindowsTarget.exeIn(store.versionDir(active));
  }

  // The reader's own Python sits next to yt-dlp (tool/fetch_windows_bins.dart).
  final readerStore = EngineStore(Directory('$dataDir/engine/reader'));
  DesktopRunner python(String module, {List<String> Function()? libs}) => DesktopRunner(
        () => '$engineDir/reader/python.exe',
        guard: guard,
        before: () => ['-X', 'utf8', '-m', 'gleaner_host', module, ...?libs?.call(), '--'],
      );
  return buildEngine(
    DesktopRunner(exe, guard: guard),
    ArgsConfig(cacheDir: '$dataDir/engine/cache', denoPath: denoPath, jsRuntime: () => quickJs.jsRuntimeArg),
    store,
    const WindowsTarget(),
    privateDir ?? Directory('${Directory.systemTemp.path}/gleaner_reaps'),
    quickJs: quickJs,
    reader: python('gleaner_reader', libs: () => pythonLibs(readerStore)),
    readerStore: readerStore,
    unpacker: python('gleaner_unpack'),
    archive: privateDir == null ? null : File('${privateDir.path}/reaped.txt'),
    checkPlaceholder: checkPlaceholder,
    onDiagnostic: onDiagnostic,
  );
}

/// The bundled deno.exe must match [denoExeSha256]. Hashing 98 MB costs
/// about a second, so a passing check is stamped with size and mtime in
/// [stamp] and redone only when the file changes.
Future<bool> _bundledDenoOk(File deno, File stamp) async {
  final st = deno.statSync();
  final key = '${st.size} ${st.modified.millisecondsSinceEpoch} $denoExeSha256';
  if (stamp.existsSync() && stamp.readAsStringSync() == key) return true;
  if ((await sha256.bind(deno.openRead()).first).toString() != denoExeSha256) return false;
  stamp.parent.createSync(recursive: true);
  stamp.writeAsStringSync(key);
  return true;
}

Future<String?> _findDeno(String engineDir, File stamp) async {
  if (!Platform.isWindows) return null;
  final paths = (Platform.environment['PATH'] ?? '').split(';');
  for (final dir in [engineDir, ...paths.where((path) => path.isNotEmpty)]) {
    final deno = File('$dir/deno.exe').absolute;
    if (!deno.existsSync()) continue;
    // A system deno is the user's own install; only the bundled copy is pinned.
    if (dir == engineDir && !await _bundledDenoOk(deno, stamp)) continue;
    try {
      final result = await Process.run(deno.path, ['--version']);
      final version = RegExp(r'^deno (\d+)\.(\d+)\.').firstMatch(result.stdout as String);
      if (result.exitCode != 0 || version == null) continue;
      final major = int.parse(version[1]!);
      final minor = int.parse(version[2]!);
      if (major > 2 || (major == 2 && minor >= 3)) return deno.path;
    } on ProcessException {
      // Try the next installation if this executable cannot start.
    }
  }
  return null;
}

/// Puts one engine together from its platform parts.
YtDlpEngine buildEngine(
  YtDlpRunner runner,
  ArgsConfig config,
  EngineStore store,
  InstallTarget target,
  Directory work, {
  QuickJs? quickJs,
  required YtDlpRunner reader,
  required EngineStore readerStore,
  required YtDlpRunner unpacker,
  File? archive,
  bool checkPlaceholder = false,
  void Function(String)? onDiagnostic,
}) {
  final http = IoHttp();
  return YtDlpEngine(
    runner: runner,
    config: config,
    store: store,
    updater: Updater(http: http, store: store, target: target, smokeTest: (version) => smokeTest(runner, config, version)),
    workDir: work,
    archive: archive,
    checkPlaceholder: checkPlaceholder,
    quickJs: quickJs,
    http: http,
    reader: reader,
    readerUpdater: Updater(
      http: http,
      store: readerStore,
      target: PythonTarget(readerAsset, unpacker),
      smokeTest: (version) => readerSmokeTest(reader, version),
      releaseApi: readerReleaseApi,
    ),
    onDiagnostic: onDiagnostic,
  );
}
