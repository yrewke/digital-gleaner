// Where the program keeps things, and how several copies of it share them.
//
//   <folder of gleaner.exe>/engine/   shipped tools, never written
//   <data>/engine/                    updates (versions/<tag>), shared by all copies
//   <data>/update.lock                held while one copy updates or repairs
//   <temp>/gleaner_cli/run-*/         one per running copy, deleted at the end

import 'dart:io';

import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/desktop.dart';

import 'call.dart';

String _env(String name, String Function() otherwise) {
  final v = Platform.environment[name];
  return v == null || v.isEmpty ? otherwise() : v;
}

/// Not the app's own data folder: the app does not take [Host]'s lock.
String dataDir() => _env('GLEANER_DATA_DIR', () => '${_env('LOCALAPPDATA', () => Directory.systemTemp.path)}\\Digital Gleaner CLI');

String engineDir() => _env('GLEANER_ENGINE_DIR', () => '${File(Platform.resolvedExecutable).parent.path}\\engine');

String packDir() => _env('GLEANER_PACK_DIR', () => '${_env('USERPROFILE', dataDir)}\\Documents\\Digital Gleaner');

final class Host {
  Host._(this.engine, this._private, this._open);

  final YtDlpEngine engine;
  final Directory _private;
  final RandomAccessFile _open; // while open, no other copy can delete _private

  static Future<Host> start({void Function(String detail)? onDiagnostic}) async {
    try {
      final (dir, open) = _privateDir();
      final engine = await createDesktopEngine(
        dataDir: dataDir(),
        bundledYtDlp: '${engineDir()}\\yt-dlp.exe',
        privateDir: dir,
        guard: Call.adopt,
        checkPlaceholder: true,
        onDiagnostic: onDiagnostic,
      );
      // Repairs an update that was cut off. If the lock is taken, the update
      // is still running in another copy and must be left alone.
      await _locked(engine.recover, wait: false);
      return Host._(engine, dir, open);
    } on FileSystemException catch (e) {
      throw GleanerError(ErrorCode.engineBroken, detail: '$e');
    }
  }

  /// Runs [body] as the only copy that changes the shared engine folder.
  /// Returns false, without running it, while another copy does.
  static Future<bool> _locked(Future<void> Function() body, {required bool wait}) async {
    final file = File('${dataDir()}\\update.lock');
    file.parent.createSync(recursive: true);
    final lock = file.openSync(mode: FileMode.append);
    try {
      for (var tries = wait ? 10 : 0;; tries--) {
        try {
          lock.lockSync();
          break;
        } on FileSystemException {
          if (tries == 0) return false;
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
      }
      await body();
      return true;
    } finally {
      lock.closeSync();
    }
  }

  Future<UpdateFinished> update(void Function(UpdateProgress) onProgress) async {
    var result = UpdateFinished(UpdateOutcome.failed, engine.store.read().active, 'another copy of gleaner is updating now');
    await _locked(wait: true, () async {
      await for (final e in engine.update()) {
        switch (e) {
          case UpdateProgress():
            onProgress(e);
          case UpdateFinished():
            result = e;
        }
      }
    });
    return result;
  }

  /// Removes this copy's temporary folder. Ended processes can hold a file for
  /// a moment longer.
  Future<void> close() async {
    _open.closeSync();
    for (var tries = 0; tries < 20 && !deleteIfUnused(_private); tries++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  static (Directory, RandomAccessFile) _privateDir() {
    final all = Directory('${Directory.systemTemp.path}\\gleaner_cli')..createSync(recursive: true);
    // Folders of copies that were killed. The age keeps a starting copy safe
    // until its file is open.
    final old = DateTime.now().subtract(const Duration(minutes: 2));
    for (final d in all.listSync().whereType<Directory>()) {
      if (d.statSync().modified.isBefore(old)) deleteIfUnused(d);
    }
    final dir = all.createTempSync('run-');
    return (dir, File('${dir.path}\\in-use').openSync(mode: FileMode.write));
  }
}
