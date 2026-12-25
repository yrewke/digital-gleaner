// Updates that are plain Python code: unpacked by our own Python, no other
// tool needed. Used for yt-dlp on Android and for the reader everywhere.

import 'dart:io';

import 'runner.dart';
import 'updater.dart';

final class PythonTarget implements InstallTarget {
  const PythonTarget(this.assetName, this.unpacker);

  @override
  final String assetName;

  /// Runs `gleaner_unpack <zip> <dir>`.
  final YtDlpRunner unpacker;

  @override
  Future<void> install(List<int> bytes, Directory dir) async {
    final zip = File('${dir.path}/asset.zip')..writeAsBytesSync(bytes, flush: true);
    try {
      final r = await unpacker.run([zip.path, dir.path]);
      if (r.exitCode != 0) throw FileSystemException('unpack failed: ${r.stderr}', dir.path);
    } finally {
      zip.deleteSync();
    }
  }

  /// The runner reads the active version from the store on each start.
  @override
  Future<void> activate(Directory? dir) async {}
}

/// Python path entries for the version of [store] that must run now: empty
/// for the bundled copy.
List<String> pythonLibs(EngineStore store) {
  final tag = store.running;
  if (tag == bundled) return const [];
  final dir = store.versionDir(tag);
  // App versions before D-038 kept yt-dlp's release file unopened; Python
  // can still import from it, only slower.
  final old = File('${dir.path}/yt-dlp');
  return [old.existsSync() ? old.path : dir.path];
}
