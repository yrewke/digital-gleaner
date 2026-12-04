// Stand-in when the real engine cannot start (e.g. Python failed to unpack on
// Android). The UI still opens; every call fails with engineBroken and
// status() says not ready, so diagnostics can show the reason.

import 'package:gleaner_core/gleaner_core.dart';

import 'quick.dart' as quick;
import 'registry.dart';

final class UnavailableEngine implements GleanerEngine {
  const UnavailableEngine(this.reason);

  /// Why the engine could not start, for the diagnostics screen.
  final String reason;

  GleanerError get _error => GleanerError(ErrorCode.engineBroken, detail: reason);

  @override
  VideoSummary? quickSummary(String url) => quick.quickSummary(url);

  @override
  Future<Probe> probe(String url) => Future.error(_error);

  @override
  Future<CollectionPage> list(ListRequest request) => Future.error(_error);

  @override
  Stream<ReapEvent> reap(ReapRequest request) => Stream.error(_error);

  @override
  List<OptionSpec> get options => [for (final e in optionRegistry) e.spec];

  @override
  Future<EngineStatus> status() async => const EngineStatus(version: 'unknown', ready: false);

  @override
  Stream<UpdateEvent> update() => Stream.value(UpdateFinished(UpdateOutcome.failed, 'unknown', 'engine did not start: $reason'));
}
