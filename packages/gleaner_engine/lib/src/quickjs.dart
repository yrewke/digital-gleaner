// QuickJS for Windows: yt-dlp's JS runtime for YouTube challenges (Android's
// library bundles its own). The pinned build lives in pins.dart.

import 'dart:io';

import 'package:crypto/crypto.dart';

import 'pins.dart';
import 'updater.dart';

export 'pins.dart' show quickJsSha256, quickJsTag, quickJsUrl;

/// File name the app ships next to the bundled yt-dlp.exe.
const quickJsFileName = 'qjs.exe';

bool _verified(File f, String sha) => f.existsSync() && sha256.convert(f.readAsBytesSync()).toString() == sha;

/// A verified qjs.exe: the [shipped] one if its hash matches, else a copy in
/// [cacheDir], downloaded from the pinned URL if needed. Null when none can be
/// verified: yt-dlp then runs without a JS runtime (degraded, still text).
Future<String?> ensureQuickJs({required String shipped, required Directory cacheDir, Http? http, String sha = quickJsSha256, String url = quickJsUrl}) async {
  if (_verified(File(shipped), sha)) return shipped;
  final copy = File('${cacheDir.path}/qjs-$sha.exe');
  if (_verified(copy, sha)) return copy.path;
  try {
    final bytes = await (http ?? IoHttp()).get(Uri.parse(url));
    if (sha256.convert(bytes).toString() != sha) return null;
    cacheDir.createSync(recursive: true);
    copy.writeAsBytesSync(bytes, flush: true);
    return copy.path;
  } on Object {
    return null;
  }
}
