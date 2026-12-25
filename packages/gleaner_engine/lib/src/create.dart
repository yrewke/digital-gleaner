// Wiring for the real platforms. Only app/ calls this.

import 'dart:io';

import 'android.dart';
import 'args.dart';
import 'create_desktop.dart';
import 'engine.dart';
import 'python.dart';
import 'updater.dart';

/// Builds the engine for this platform.
///
/// Android: needs nothing; folders come from the plugin.
/// Windows: [dataDir] (app support folder) and [bundledYtDlp] (the yt-dlp.exe
/// shipped with the app) are required. JS runtime order: bundled deno.exe,
/// then a deno 2.3+ on PATH, then qjs.exe next to [bundledYtDlp] (checked
/// against the pinned hash). Nothing is fetched at start (privacy rule); a
/// missing qjs.exe is fetched only when the user runs update().
///
/// [onDiagnostic] gets the real reason when one reader silently replaces
/// another or a result is incomplete.
Future<YtDlpEngine> createEngine({String? dataDir, String? bundledYtDlp, void Function(String detail)? onDiagnostic}) async {
  final engine = await _create(dataDir, bundledYtDlp, onDiagnostic);
  await engine.recover();
  return engine;
}

Future<YtDlpEngine> _create(String? dataDir, String? bundledYtDlp, void Function(String)? onDiagnostic) async {
  if (Platform.isAndroid) {
    final paths = await androidInit();
    final store = EngineStore(Directory('${paths.filesDir}/gleaner_engine'));
    final readerStore = EngineStore(Directory('${store.root.path}/reader'));
    final unpacker = AndroidRunner('gleaner_unpack');
    return buildEngine(
      AndroidRunner('yt_dlp', libs: () => pythonLibs(store)),
      ArgsConfig(cacheDir: '${paths.cacheDir}/yt-dlp', jsRuntime: () => 'quickjs:${paths.nativeLibraryDir}/libqjs.so'),
      store,
      PythonTarget('yt-dlp', unpacker),
      Directory('${paths.cacheDir}/reaps'),
      reader: AndroidRunner('gleaner_reader', libs: () => pythonLibs(readerStore)),
      readerStore: readerStore,
      unpacker: unpacker,
      onDiagnostic: onDiagnostic,
    );
  }
  if (dataDir == null || bundledYtDlp == null) {
    throw ArgumentError('dataDir and bundledYtDlp are required on desktop');
  }
  return createDesktopEngine(dataDir: dataDir, bundledYtDlp: bundledYtDlp, onDiagnostic: onDiagnostic);
}
