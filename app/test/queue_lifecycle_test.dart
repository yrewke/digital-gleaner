import 'dart:async';

import 'package:digital_gleaner/queue_lifecycle.dart';
import 'package:digital_gleaner/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

void main() {
  testWidgets('only a resumed queue with work keeps the screen awake', (
    tester,
  ) async {
    final engine = _GatedEngine();
    final services = await createServices(MemoryStore(), engine: engine);
    final queue = services.queue;
    const url = 'https://youtu.be/gleaner0001';
    final video = (await engine.probe(url) as VideoProbe).video;
    await queue.add(video, const ReapSettings());
    final calls = <bool>[];

    Future<void> change(AppLifecycleState state) async {
      // ignore: invalid_use_of_protected_member
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }

    await tester.pumpWidget(
      GleanerScope(
        services: services,
        child: QueueLifecycle(
          setWakelock: ({required bool enable}) async {
            calls.add(enable);
          },
          holdInBackground: true,
          child: const SizedBox.shrink(),
        ),
      ),
    );
    // No platform state yet counts as in front, so the queue starts.
    expect(queue.isHeld, isFalse);
    expect(queue.current.runningIndex, 0);
    expect(calls, [true]);

    await change(AppLifecycleState.inactive);
    expect(queue.isHeld, isFalse);
    expect(calls.last, isFalse);
    await change(AppLifecycleState.hidden);
    expect(queue.isHeld, isTrue);
    expect(queue.current.runningIndex, 0);

    await change(AppLifecycleState.resumed);
    expect(queue.isHeld, isFalse);
    await change(AppLifecycleState.paused);
    expect(queue.isHeld, isTrue);
    expect(calls.last, isFalse);

    await change(AppLifecycleState.resumed);
    await change(AppLifecycleState.detached);
    expect(queue.isHeld, isTrue);
    expect(calls.last, isFalse);

    await change(AppLifecycleState.resumed);
    expect(calls.last, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(calls, [true, false, true, false, true, false, true, false]);
    engine.finish.complete();
    await tester.pump();
  });

  testWidgets('a desktop keeps reaping when the window is hidden', (
    tester,
  ) async {
    final engine = _GatedEngine();
    final services = await createServices(MemoryStore(), engine: engine);
    final queue = services.queue;
    final video =
        (await engine.probe('https://youtu.be/gleaner0001') as VideoProbe)
            .video;
    await queue.add(video, const ReapSettings());
    await tester.pumpWidget(
      GleanerScope(
        services: services,
        child: QueueLifecycle(
          setWakelock: ({required bool enable}) async {},
          holdInBackground: false,
          child: const SizedBox.shrink(),
        ),
      ),
    );
    expect(queue.isHeld, isFalse);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      // ignore: invalid_use_of_protected_member
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    expect(queue.isHeld, isFalse);
    expect(queue.current.runningIndex, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    engine.finish.complete();
    await tester.pump();
  });
}

class _GatedEngine extends FakeGleanerEngine {
  _GatedEngine() : super(step: Duration.zero);

  final finish = Completer<void>();

  @override
  Stream<ReapEvent> reap(ReapRequest request) async* {
    await finish.future;
    yield* super.reap(request);
  }
}
