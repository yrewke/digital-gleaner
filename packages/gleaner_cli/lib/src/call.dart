// One user request: a time limit, cancel, and every process it started.

import 'dart:async';

import 'job.dart';

/// A step ended before its result: by the user or by its time limit.
final class Stopped implements Exception {
  const Stopped({required this.timedOut});
  final bool timedOut;
}

final class Call {
  Call({this.onProgress});
  final void Function(String message)? onProgress;

  void progress(String message) => onProgress?.call(message);

  bool cancelled = false;
  _Step? _step;

  void cancel() {
    cancelled = true;
    _step?.stop(timedOut: false);
  }

  /// Runs [body] for at most [limit] (null = no limit). When it is stopped, its
  /// processes end and [Stopped] is thrown at once.
  Future<T> step<T>(Duration? limit, Future<T> Function() body) async {
    if (cancelled) throw const Stopped(timedOut: false);
    final step = _step = _Step();
    final timer = limit == null ? null : Timer(limit, () => step.stop(timedOut: true));
    try {
      // The engine's calls have no handle to cancel them by. The zone tells
      // [adopt] which step started a process.
      return await Future.any([runZoned(body, zoneValues: {#gleanerStep: step}), step.stopped.future]);
    } finally {
      timer?.cancel();
      step.end();
    }
  }

  /// The engine's process guard.
  static void Function() adopt(int pid) {
    final end = endWithTree(pid);
    final step = Zone.current[#gleanerStep] as _Step?;
    step?.onEnd(end);
    return end;
  }

  /// [stop] runs when the current step ends, at once if it has ended.
  static void onEnd(void Function() stop) => (Zone.current[#gleanerStep] as _Step?)?.onEnd(stop);
}

final class _Step {
  final stopped = Completer<Never>();
  final _onEnd = <void Function()>[];
  bool _over = false;

  void onEnd(void Function() stop) => _over ? stop() : _onEnd.add(stop);

  void stop({required bool timedOut}) {
    if (_over) return;
    stopped.completeError(Stopped(timedOut: timedOut));
    end();
  }

  void end() {
    if (_over) return;
    _over = true;
    for (final stop in _onEnd.reversed) {
      stop();
    }
  }
}
