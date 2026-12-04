// Digital Gleaner engine contract draft (P0-A).
// The only door to yt-dlp. Callers pass typed requests from gleaner_core and get
// typed results. No caller ever sees a yt-dlp flag or raw yt-dlp output.

import 'models.dart';
import 'options.dart';

abstract interface class GleanerEngine {
  /// Find out what [url] is: one video or a collection. For a collection the
  /// first page uses [ListRequest] defaults. Throws [GleanerError].
  Future<Probe> probe(String url);

  /// Instant, offline guess from the URL alone: id, url, platform and a
  /// display-only thumbnail URL, with `title` empty. Null when the URL is not
  /// a single video the engine recognises. Shown while [probe] runs (probe can
  /// take 15 to 30 s on a phone). Never touches the network.
  VideoSummary? quickSummary(String url);

  /// List a channel, playlist or search fast (flat, no per-video requests).
  Future<CollectionPage> list(ListRequest request);

  /// Reap one video. Emits [ReapProgress] events, then one [ReapDone].
  /// Errors arrive as a stream error of type [GleanerError].
  /// Cancelling the subscription stops the work and kills the process.
  /// A successful reap is recorded so [ListRequest.skipReaped] can skip it.
  Stream<ReapEvent> reap(ReapRequest request);

  /// Advanced options this engine build supports, in display order.
  List<OptionSpec> get options;

  Future<EngineStatus> status();

  /// Check for a newer yt-dlp, install it, smoke-test it, roll back on failure.
  /// Ends with [UpdateFinished]. Never throws for "no update".
  Stream<UpdateEvent> update();
}

final class EngineStatus {
  const EngineStatus({
    required this.version,
    required this.ready,
    this.previousVersion,
    this.lastChecked,
    this.lastSmokeTestOk,
    this.jsRuntimeOk = true,
    this.jsRuntimeProblem,
  });

  /// Active yt-dlp version, e.g. `2026.11.23`.
  final String version;

  /// False when yt-dlp is missing or broken; see [GleanerError.detail] on use.
  final bool ready;

  /// Kept for rollback.
  final String? previousVersion;
  final DateTime? lastChecked;
  final bool? lastSmokeTestOk;

  /// False when YouTube's JS runtime (QuickJS) is missing or fails its hash
  /// check. yt-dlp then runs degraded. Android is always true.
  final bool jsRuntimeOk;

  /// Diagnostics text, e.g. `qjs.exe missing`. Null when [jsRuntimeOk].
  final String? jsRuntimeProblem;
}

enum UpdateStage { checking, downloading, verifying, smokeTest }

sealed class UpdateEvent {
  const UpdateEvent();
}

final class UpdateProgress extends UpdateEvent {
  const UpdateProgress(this.stage, [this.fraction]);
  final UpdateStage stage;
  final double? fraction;
}

enum UpdateOutcome { upToDate, updated, rolledBack, failed }

final class UpdateFinished extends UpdateEvent {
  const UpdateFinished(this.outcome, this.version, [this.detail]);
  final UpdateOutcome outcome;

  /// Active version after the update attempt.
  final String version;
  final String? detail;
}

/// One registry entry: the spec the UI renders plus the flags it maps to.
/// A new yt-dlp option = one new [OptionEntry] in the engine's list.
final class OptionEntry {
  const OptionEntry(this.spec, this.toArgs);
  final OptionSpec spec;

  /// yt-dlp arguments for a value. Return [] when the value means "off".
  final List<String> Function(Object value) toArgs;
}
