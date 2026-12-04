import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/gleaner_engine.dart';

void main() {
  const engine = UnavailableEngine('python unpack failed');
  final broken = isA<GleanerError>()
      .having((e) => e.code, 'code', ErrorCode.engineBroken)
      .having((e) => e.detail, 'detail', 'python unpack failed');

  test('every call fails with engineBroken and the reason', () async {
    await expectLater(engine.probe('https://youtu.be/jNQXAC9IVRw'), throwsA(broken));
    await expectLater(engine.list(const ListRequest('https://www.youtube.com/@jawed')), throwsA(broken));
    await expectLater(engine.reap(const ReapRequest('https://youtu.be/jNQXAC9IVRw')), emitsError(broken));
  });

  test('status not ready; update reports failure, never throws', () async {
    final s = await engine.status();
    expect((s.ready, s.version), (false, 'unknown'));
    final last = await engine.update().last as UpdateFinished;
    expect(last.outcome, UpdateOutcome.failed);
    expect(last.detail, contains('python unpack failed'));
  });

  test('UI still gets options and instant link cards', () {
    expect(engine.options, hasLength(4));
    expect(engine.quickSummary('https://youtu.be/jNQXAC9IVRw')!.id, 'jNQXAC9IVRw');
  });
}
