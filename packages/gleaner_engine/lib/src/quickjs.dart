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

/// Finds a verified qjs.exe. Privacy rule: [locate] never touches the network;
/// only [fetch] does, and the engine calls it only from update() (a user
/// action). Without a verified copy yt-dlp runs with no JS runtime: degraded,
/// still text.
final class QuickJs {
  QuickJs({required this.shipped, required this.cacheDir, this.sha = quickJsSha256, this.url = quickJsUrl});

  /// qjs.exe shipped next to the bundled yt-dlp.exe.
  final String shipped;

  /// Where [fetch] keeps a downloaded copy.
  final Directory cacheDir;
  final String sha;
  final String url;

  String? _path;
  String? _problem = 'not checked';

  File get _copy => File('${cacheDir.path}/qjs-$sha.exe');

  /// Verified path, or null when running without a JS runtime.
  String? get path => _path;

  /// Why [path] is null, for diagnostics.
  String? get problem => _problem;

  /// `--js-runtimes` value for yt-dlp, or null.
  String? get jsRuntimeArg => _path == null ? null : 'quickjs:$_path';

  /// Checks the shipped file, then a fetched copy. No network.
  String? locate() {
    for (final f in [File(shipped), _copy]) {
      if (_verified(f, sha)) {
        _problem = null;
        return _path = f.path;
      }
    }
    _problem = File(shipped).existsSync() ? 'qjs.exe hash does not match $quickJsTag' : 'qjs.exe missing';
    return _path = null;
  }

  /// Downloads and verifies the pinned build when [locate] finds none.
  /// Returns null on success, else the reason.
  Future<String?> fetch(Http http) async {
    if (locate() != null) return null;
    try {
      final bytes = await http.get(Uri.parse(url));
      if (sha256.convert(bytes).toString() != sha) return _problem = 'downloaded qjs.exe hash mismatch';
      cacheDir.createSync(recursive: true);
      _copy.writeAsBytesSync(bytes, flush: true);
    } on Object catch (e) {
      return _problem = 'qjs.exe download failed: $e';
    }
    return locate() == null ? _problem : null;
  }
}
