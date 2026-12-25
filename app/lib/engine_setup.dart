// Builds the real yt-dlp engine for this platform (owner: engine engineer).
//
// Windows: yt-dlp and qjs.exe are bundled at <exe dir>/engine/ (Codex task
// 010 installs them there); engine data lives in the app support folder.
// Android: everything comes from the gleaner_engine plugin.
//
// If the engine cannot start, the app still opens with UnavailableEngine:
// calls fail with engineBroken and diagnostics show the reason.
// Debug builds only: --dart-define=GLEANER_FAKE_ENGINE=true uses sample data.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:gleaner_engine/gleaner_engine.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _useFake = bool.fromEnvironment('GLEANER_FAKE_ENGINE');

/// `<exe dir>/engine/yt-dlp.exe`, where the Windows build bundles yt-dlp.
String bundledYtDlpPath() => p.join(File(Platform.resolvedExecutable).parent.path, 'engine', 'yt-dlp.exe');

/// [onDiagnostic] gets engine details the user interface does not show.
Future<GleanerEngine> createAppEngine({void Function(String detail)? onDiagnostic}) async {
  if (kDebugMode && _useFake) return FakeGleanerEngine();
  try {
    if (Platform.isAndroid) return await createEngine(onDiagnostic: onDiagnostic);
    if (Platform.isWindows) {
      final support = await getApplicationSupportDirectory();
      return await createEngine(dataDir: support.path, bundledYtDlp: bundledYtDlpPath(), onDiagnostic: onDiagnostic);
    }
    return UnavailableEngine('unsupported platform: ${Platform.operatingSystem}');
  } on Object catch (e) {
    return UnavailableEngine('$e');
  }
}
