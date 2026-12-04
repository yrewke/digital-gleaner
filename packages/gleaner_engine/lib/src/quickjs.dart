// QuickJS for Windows: yt-dlp's JS runtime for YouTube challenges (Android's
// library bundles its own). Pinned build: change these three constants to
// move to a new release; the hash comes from the release's asset digest.

import 'dart:io';

import 'package:crypto/crypto.dart';

import 'updater.dart';

const quickJsTag = 'v0.18.0';
const quickJsUrl = 'https://github.com/quickjs-ng/quickjs/releases/download/$quickJsTag/qjs-windows-x86_64.exe';
const quickJsSha256 = 'ff03398d74ea6e6bd3a8e58058f7003225abcac229d7d57775b7aaae812a49c7';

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
