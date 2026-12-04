// The one platform seam: start yt-dlp with arguments, read its output, kill it.
// Everything else in this package is pure Dart and platform free.

/// Final output of one yt-dlp process.
final class RunResult {
  const RunResult(this.exitCode, this.stdout, this.stderr);
  final int exitCode;
  final String stdout;
  final String stderr;
}

/// A running yt-dlp process.
abstract interface class RunHandle {
  /// Output lines as they arrive, for progress only. Desktop sends stdout and
  /// stderr; Android sends stdout (the library gives no stderr callback).
  Stream<String> get lines;

  /// Completes when the process exits. Never throws for a non-zero exit.
  Future<RunResult> get result;

  /// Stops the process. [result] then completes with a non-zero exit.
  Future<void> kill();
}

/// Thrown by [YtDlpRunner.start] when yt-dlp cannot start at all.
final class RunnerStartException implements Exception {
  const RunnerStartException(this.message);
  final String message;
  @override
  String toString() => 'RunnerStartException: $message';
}

abstract interface class YtDlpRunner {
  /// Starts yt-dlp with [args]. Throws [RunnerStartException] if it cannot.
  Future<RunHandle> start(List<String> args);
}

/// Convenience: run to the end and return the result.
extension RunToEnd on YtDlpRunner {
  Future<RunResult> run(List<String> args) async => (await start(args)).result;
}
