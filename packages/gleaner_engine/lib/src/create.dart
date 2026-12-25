// Wiring for the real platforms. Only app/ calls this.

import 'dart:io';

import 'package:crypto/crypto.dart';

import 'android.dart';
import 'args.dart';
import 'desktop.dart';
import 'engine.dart';
import 'pins.dart';
import 'quickjs.dart';
import 'runner.dart';
import 'updater.dart';

/// Builds the engine for this platform.
///
/// Android: needs nothing; folders come from the plugin.
/// Windows: [dataDir] (app support folder) and [bundledYtDlp] (the yt-dlp.exe
/// shipped with the app) are required. JS runtime order: bundled deno.exe,
/// then a deno 2.3+ on PATH, then qjs.exe next to [bundledYtDlp] (checked
/// against the pinned hash). Nothing is fetched at start (privacy rule); a
/// missing qjs.exe is fetched only when the user runs update().
Future<YtDlpEngine> createEngine({String? dataDir, String? bundledYtDlp}) async {
  final engine = await _create(dataDir, bundledYtDlp);
  await engine.recover();
  return engine;
}

Future<YtDlpEngine> _create(String? dataDir, String? bundledYtDlp) async {
  if (Platform.isAndroid) {
    final paths = await androidInit();
    final store = EngineStore(Directory('${paths.filesDir}/gleaner_engine'));
    List<String> libs() {
      final active = store.running;
      return [if (active != bundled) AndroidTarget.libIn(store.versionDir(active))];
    }

    return _build(
      AndroidRunner('yt_dlp', libs: libs),
      ArgsConfig(cacheDir: '${paths.cacheDir}/yt-dlp', jsRuntime: () => 'quickjs:${paths.nativeLibraryDir}/libqjs.so'),
      store,
      const AndroidTarget(),
      Directory('${paths.cacheDir}/reaps'),
    );
  }
  if (dataDir == null || bundledYtDlp == null) {
    throw ArgumentError('dataDir and bundledYtDlp are required on desktop');
  }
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

  return _build(
    DesktopRunner(exe),
    ArgsConfig(cacheDir: '$dataDir/engine/cache', denoPath: denoPath, jsRuntime: () => quickJs.jsRuntimeArg),
    store,
    const WindowsTarget(),
    Directory('${Directory.systemTemp.path}/gleaner_reaps'),
    quickJs: quickJs,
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

YtDlpEngine _build(YtDlpRunner runner, ArgsConfig config, EngineStore store, InstallTarget target, Directory work, {QuickJs? quickJs}) {
  final http = IoHttp();
  final updater = Updater(
    http: http,
    store: store,
    target: target,
    smokeTest: (version) => smokeTest(runner, config, version),
  );
  return YtDlpEngine(
    runner: runner,
    config: config,
    store: store,
    updater: updater,
    workDir: work,
    quickJs: quickJs,
    http: http,
  );
}
