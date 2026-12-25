// Android adapter: Python (Chaquopy) through the plugin's channels. Kotlin
// only starts, streams and kills runs; Dart does everything else.

import 'dart:async';

import 'package:flutter/services.dart';

import 'runner.dart';

const _method = MethodChannel('gleaner_engine');
const _events = EventChannel('gleaner_engine/lines');

/// App folders as Android reports them.
final class AndroidPaths {
  const AndroidPaths(this.filesDir, this.cacheDir, this.nativeLibraryDir);
  final String filesDir;
  final String cacheDir;

  /// The only folder an Android app may execute files from.
  final String nativeLibraryDir;
}

Future<AndroidPaths> androidInit() async {
  final m = (await _method.invokeMapMethod<String, Object?>('init'))!;
  return AndroidPaths(m['filesDir'] as String, m['cacheDir'] as String, m['nativeLibraryDir'] as String);
}

/// Runs `main(args)` of one Python [module] in a process that can be killed.
final class AndroidRunner implements YtDlpRunner {
  AndroidRunner(this.module, {this.libs = _none});
  final String module;

  /// Downloaded code to use instead of the bundled copy. Read on every
  /// start, so an update or rollback takes effect on the next call.
  final List<String> Function() libs;

  static List<String> _none() => const [];
  static int _next = 0;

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
    final result = _method.invokeMapMethod<String, Object?>('run', {'id': id, 'module': module, 'args': args, 'libs': libs()}).then((m) {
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
