// Wiring for the real platforms. Only app/ calls this.

import 'dart:io';

import 'android.dart';
import 'args.dart';
import 'desktop.dart';
import 'engine.dart';
import 'quickjs.dart';
import 'runner.dart';
import 'updater.dart';

/// Builds the engine for this platform.
///
/// Android: needs nothing; folders come from the plugin.
/// Windows: [dataDir] (app support folder) and [bundledYtDlp] (the yt-dlp.exe
/// shipped with the app) are required. qjs.exe is expected next to
/// [bundledYtDlp]; it is checked against the pinned hash (quickjs.dart) and
/// fetched from the pinned URL if missing or changed.
Future<YtDlpEngine> createEngine({String? dataDir, String? bundledYtDlp}) async {
  if (Platform.isAndroid) {
    final paths = await androidInit();
    final store = EngineStore(Directory('${paths.filesDir}/gleaner_engine'));
    // Android's library adds its own QuickJS runtime to every call.
    return _build(AndroidRunner(), ArgsConfig(cacheDir: '${paths.cacheDir}/yt-dlp'), store,
        const AndroidTarget(), Directory('${paths.cacheDir}/reaps'));
  }
  if (dataDir == null || bundledYtDlp == null) {
    throw ArgumentError('dataDir and bundledYtDlp are required on desktop');
  }
  final store = EngineStore(Directory('$dataDir/engine'));
  final quickJs = await ensureQuickJs(
    shipped: '${File(bundledYtDlp).parent.path}/$quickJsFileName',
    cacheDir: Directory('$dataDir/engine/quickjs'),
  );
  String exe() {
    final active = store.read().active;
    return active == bundled ? bundledYtDlp : WindowsTarget.exeIn(store.versionDir(active));
  }

  return _build(
    DesktopRunner(exe),
    ArgsConfig(cacheDir: '$dataDir/engine/cache', jsRuntime: quickJs == null ? null : 'quickjs:$quickJs'),
    store,
    const WindowsTarget(),
    Directory('${Directory.systemTemp.path}/gleaner_reaps'),
  );
}

YtDlpEngine _build(YtDlpRunner runner, ArgsConfig config, EngineStore store, InstallTarget target, Directory work) {
  final updater = Updater(
    http: IoHttp(),
    store: store,
    target: target,
    smokeTest: (version) => smokeTest(runner, config, version),
  );
  return YtDlpEngine(runner: runner, config: config, store: store, updater: updater, workDir: work);
}
