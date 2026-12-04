// Android adapter: youtubedl-android through the plugin's channels.
// Kotlin only starts, streams and kills yt-dlp; Dart does everything else.

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'runner.dart';
import 'updater.dart';

const _method = MethodChannel('gleaner_engine');
const _events = EventChannel('gleaner_engine/lines');

/// App folders as Android reports them.
final class AndroidPaths {
  const AndroidPaths(this.filesDir, this.cacheDir);
  final String filesDir;
  final String cacheDir;
}

/// Initialises the library (unzips Python on first start) and returns paths.
Future<AndroidPaths> androidInit() async {
  final m = (await _method.invokeMapMethod<String, Object?>('init'))!;
  return AndroidPaths(m['filesDir'] as String, m['cacheDir'] as String);
}

final class AndroidRunner implements YtDlpRunner {
  int _next = 0;

  /// One shared listener; lines are routed to the run that owns them.
  static final _byId = <String, StreamController<String>>{};
  static StreamSubscription<Object?>? _sub;

  @override
  Future<RunHandle> start(List<String> args) async {
    _sub ??= _events.receiveBroadcastStream().listen((e) {
      if (e is Map) _byId[e['id']]?.add(e['line'] as String);
    });
    final id = 'run-${DateTime.now().microsecondsSinceEpoch}-${_next++}';
    final lines = StreamController<String>.broadcast();
    _byId[id] = lines;
    final result = _method.invokeMapMethod<String, Object?>('run', {'id': id, 'args': args}).then((m) {
      return RunResult(m!['exitCode'] as int, m['out'] as String, m['err'] as String);
    }, onError: (Object e) {
      if (e is PlatformException && e.code == 'start') throw RunnerStartException(e.message ?? 'start failed');
      return RunResult(1, '', '$e');
    }).whenComplete(() {
      _byId.remove(id);
      lines.close();
    });
    return _AndroidHandle(id, lines.stream, result);
  }
}

final class _AndroidHandle implements RunHandle {
  _AndroidHandle(this._id, this.lines, this.result);
  final String _id;
  @override
  final Stream<String> lines;
  @override
  final Future<RunResult> result;

  @override
  Future<void> kill() => _method.invokeMethod<void>('kill', {'id': _id});
}

/// Android install: the release's `yt-dlp` zipapp, run by the library's
/// Python. Activation copies it to the one path the library runs.
final class AndroidTarget implements InstallTarget {
  const AndroidTarget();

  @override
  String get assetName => 'yt-dlp';

  @override
  Future<void> install(List<int> bytes, Directory dir) async {
    File('${dir.path}/yt-dlp').writeAsBytesSync(bytes, flush: true);
  }

  @override
  Future<void> activate(Directory? dir) =>
      _method.invokeMethod<void>('activate', {'path': dir == null ? null : '${dir.path}/yt-dlp'});
}
