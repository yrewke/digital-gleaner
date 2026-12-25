// Desktop adapter: programs through Process. Windows today; the same
// code works on Linux and macOS with their release assets.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'runner.dart';
import 'updater.dart';

/// Takes charge of a process that just started (its id) and returns what ends
/// it together with everything it started. That function is called on cancel and
/// again after the process has ended.
typedef ProcessGuard = void Function() Function(int pid);

final class DesktopRunner implements YtDlpRunner {
  /// [executable] is read on every start, so an update or rollback takes
  /// effect on the next call.
  DesktopRunner(this.executable, {this.before = _none, this.guard});
  final String Function() executable;

  /// Arguments in front of every call, e.g. which Python module to run. Read
  /// on every start too.
  final List<String> Function() before;
  static List<String> _none() => const [];

  /// Null: a kill ends the started process only.
  final ProcessGuard? guard;

  @override
  Future<RunHandle> start(List<String> args) async {
    final exe = executable();
    if (!File(exe).existsSync()) throw RunnerStartException('not found: $exe');
    try {
      final p = await Process.start(exe, [...before(), ...args], environment: const {'PYTHONIOENCODING': 'utf-8'});
      final end = guard?.call(p.pid);
      unawaited(p.stdin.close()); // no run reads stdin; never let one wait on it
      return _ProcessHandle(p, end);
    } on ProcessException catch (e) {
      throw RunnerStartException(e.message);
    }
  }
}

final class _ProcessHandle implements RunHandle {
  _ProcessHandle(this._p, this._end) {
    final out = StringBuffer(), err = StringBuffer();
    result = Future.wait<Object?>([
      _p.exitCode,
      _split(_p.stdout, out).forEach(_lines.add),
      _split(_p.stderr, err).forEach(_lines.add),
    ]).then((v) {
      _lines.close();
      _end?.call();
      return RunResult(v[0] as int, '$out', '$err');
    });
  }

  final Process _p;
  final void Function()? _end;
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
    _end?.call();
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
