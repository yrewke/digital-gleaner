// Desktop adapter: yt-dlp binary through Process. Windows today; the same
// code works on Linux and macOS with their release assets.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'runner.dart';
import 'updater.dart';

final class DesktopRunner implements YtDlpRunner {
  /// [executable] is read on every start, so an update or rollback takes
  /// effect on the next call.
  DesktopRunner(this.executable);
  final String Function() executable;

  @override
  Future<RunHandle> start(List<String> args) async {
    final exe = executable();
    if (!File(exe).existsSync()) throw RunnerStartException('yt-dlp not found at $exe');
    try {
      final p = await Process.start(exe, args, environment: const {'PYTHONIOENCODING': 'utf-8'});
      unawaited(p.stdin.close()); // yt-dlp never reads stdin; never let it wait on one
      return _ProcessHandle(p);
    } on ProcessException catch (e) {
      throw RunnerStartException(e.message);
    }
  }
}

final class _ProcessHandle implements RunHandle {
  _ProcessHandle(this._p) {
    final out = StringBuffer(), err = StringBuffer();
    result = Future.wait<Object?>([
      _p.exitCode,
      _split(_p.stdout, out).forEach(_lines.add),
      _split(_p.stderr, err).forEach(_lines.add),
    ]).then((v) {
      _lines.close();
      return RunResult(v[0] as int, '$out', '$err');
    });
  }

  final Process _p;
  final _lines = StreamController<String>.broadcast();

  /// Decodes [s], keeps the full text in [keep], and yields lines.
  static Stream<String> _split(Stream<List<int>> s, StringBuffer keep) => s
      .transform(const Utf8Decoder(allowMalformed: true))
      .map((chunk) {
        keep.write(chunk);
        return chunk;
      })
      .transform(const LineSplitter());

  @override
  Stream<String> get lines => _lines.stream;

  @override
  late final Future<RunResult> result;

  @override
  Future<void> kill() async {
    _p.kill(); // TerminateProcess on Windows: immediate
  }
}

/// Windows install: the onedir `yt-dlp_win.zip` (starts faster than the
/// onefile exe), unpacked with the tar.exe that ships with Windows 10+.
final class WindowsTarget implements InstallTarget {
  const WindowsTarget();

  @override
  String get assetName => 'yt-dlp_win.zip';

  static String exeIn(Directory dir) => '${dir.path}\\yt-dlp.exe';

  @override
  Future<void> install(List<int> bytes, Directory dir) async {
    final zip = File('${dir.path}\\asset.zip')..writeAsBytesSync(bytes);
    final r = await Process.run('tar', ['-xf', zip.path, '-C', dir.path]);
    zip.deleteSync();
    if (r.exitCode != 0 || !File(exeIn(dir)).existsSync()) {
      throw FileSystemException('unzip failed: ${r.stderr}', dir.path);
    }
  }

  /// The runner reads the active version from the store on each start.
  @override
  Future<void> activate(Directory? dir) async {}
}
