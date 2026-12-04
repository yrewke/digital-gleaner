import 'dart:async';
import 'dart:math';

import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:test/test.dart';

const _settings = ReapSettings(preset: CommentPreset.none);

VideoSummary _video(int index, {String platform = 'youtube'}) => VideoSummary(
  id: 'gleaner${index.toString().padLeft(4, '0')}',
  url:
      'https://www.youtube.com/watch?v=gleaner${index.toString().padLeft(4, '0')}',
  platform: platform,
  title: 'Video $index',
);

final class _Clock {
  var now = DateTime.utc(2026, 12, 4);
  final waits = <Duration>[];

  Future<void> wait(Duration duration) async {
    waits.add(duration);
    now = now.add(duration);
  }
}

final class _Engine extends FakeGleanerEngine {
  _Engine({this.errors = const {}, this.gates = const {}})
    : super(step: Duration.zero);

  final Map<int, GleanerError> errors;
  final Map<int, Completer<void>> gates;
  final urls = <String>[];
  var active = 0;
  var peakActive = 0;

  @override
  Stream<ReapEvent> reap(ReapRequest request) async* {
    urls.add(request.url);
    final attempt = urls.length;
    peakActive = max(++active, peakActive);
    try {
      final gate = gates[attempt];
      if (gate != null) {
        yield const ReapProgress(ReapStage.info);
        await gate.future;
      }
      final error = errors[attempt];
      if (error != null) throw error;
      yield* super.reap(request);
    } finally {
      active--;
    }
  }
}

ReapQueue _queue(_Engine engine, _Clock clock, {MemoryStore? store}) =>
    ReapQueue(
      engine: engine,
      store: store ?? MemoryStore(),
      now: () => clock.now,
      wait: clock.wait,
      random: Random(4),
    );

Future<QueueSnapshot> _until(
  ReapQueue queue,
  bool Function(QueueSnapshot) matches,
) async {
  final current = queue.current;
  if (matches(current)) return current;
  return queue.changes.firstWhere(matches);
}

int _count(QueueSnapshot snapshot, QueueStatus status) =>
    snapshot.counts[status]!;

void main() {
  test(
    'processes in order with one reap and 5–10 s pacing per platform',
    () async {
      final engine = _Engine();
      final clock = _Clock();
      final queue = _queue(engine, clock);
      final a = _video(1);
      final b = _video(2, platform: 'other');
      final c = _video(3);
      final d = _video(4);
      final running = <int>[];
      final subscription = queue.changes.listen((snapshot) {
        final index = snapshot.runningIndex;
        if (index != null && (running.isEmpty || running.last != index)) {
          running.add(index);
        }
      });
      addTearDown(subscription.cancel);

      await queue.addAll([a, b, c, d], _settings);
      final done = await _until(queue, (s) => _count(s, QueueStatus.done) == 4);
      expect(done.items.map((item) => item.reap!.video.id), [
        a.id,
        b.id,
        c.id,
        d.id,
      ]);
      expect(engine.urls, [a.url, b.url, c.url, d.url]);
      expect(engine.peakActive, 1);
      expect(running, [0, 1, 2, 3]);
      expect(clock.waits, hasLength(2));
      for (final duration in clock.waits) {
        expect(duration.inMilliseconds, inInclusiveRange(5000, 10000));
      }
      await queue.clearDone();
      expect(queue.current.items, isEmpty);
    },
  );

  test('rate limit retries the same item after 1, 2 and 4 minutes', () async {
    const limited = GleanerError(ErrorCode.rateLimited);
    final engine = _Engine(errors: {1: limited, 2: limited, 3: limited});
    final clock = _Clock();
    final start = clock.now;
    final queue = _queue(engine, clock);
    final deadlines = <DateTime>[];
    final subscription = queue.changes.listen((snapshot) {
      final until = snapshot.pausedUntil['youtube'];
      if (until != null) deadlines.add(until);
    });
    addTearDown(subscription.cancel);

    final video = _video(1);
    await queue.add(video, _settings);
    await _until(queue, (s) => _count(s, QueueStatus.done) == 1);
    expect(engine.urls, List.filled(4, video.url));
    expect(clock.waits, [
      const Duration(minutes: 1),
      const Duration(minutes: 2),
      const Duration(minutes: 4),
    ]);
    expect(deadlines, [
      start.add(const Duration(minutes: 1)),
      start.add(const Duration(minutes: 3)),
      start.add(const Duration(minutes: 7)),
    ]);
    expect(queue.current.pausedUntil, isEmpty);
  });

  test(
    'rate limit honors retryAfter and caps later backoff at 60 min',
    () async {
      const retryAfter = Duration(seconds: 2);
      final engine = _Engine(
        errors: {
          1: const GleanerError(ErrorCode.rateLimited, retryAfter: retryAfter),
          for (var i = 2; i <= 8; i++)
            i: const GleanerError(ErrorCode.rateLimited),
        },
      );
      final clock = _Clock();
      final queue = _queue(engine, clock);
      await queue.add(_video(1), _settings);
      await _until(queue, (s) => _count(s, QueueStatus.done) == 1);
      expect(clock.waits, [
        retryAfter,
        for (final minutes in [2, 4, 8, 16, 32, 60, 60])
          Duration(minutes: minutes),
      ]);
    },
  );

  test(
    'network retries three times, fails, and continues with the next item',
    () async {
      const network = GleanerError(ErrorCode.network);
      final engine = _Engine(errors: {for (var i = 1; i <= 4; i++) i: network});
      final clock = _Clock();
      final queue = _queue(engine, clock);
      final a = _video(1);
      final b = _video(2, platform: 'other');
      await queue.addAll([a, b], _settings);
      final done = await _until(queue, (s) => _count(s, QueueStatus.done) == 1);
      expect(done.items.first.status, QueueStatus.failed);
      expect(done.items.first.error, same(network));
      expect(engine.urls, [...List.filled(4, a.url), b.url]);
      expect(clock.waits, [
        for (final minutes in [1, 2, 4]) Duration(minutes: minutes),
      ]);
    },
  );

  test(
    'engineBroken pauses all items until resume retries the same item',
    () async {
      final engine = _Engine(
        errors: {1: const GleanerError(ErrorCode.engineBroken)},
      );
      final queue = _queue(engine, _Clock());
      final a = _video(1);
      final b = _video(2, platform: 'other');
      await queue.addAll([a, b], _settings);
      final stopped = await _until(queue, (s) => s.isPaused);
      expect(stopped.items.map((item) => item.status), [
        QueueStatus.paused,
        QueueStatus.waiting,
      ]);
      expect(stopped.items.first.error!.code, ErrorCode.engineBroken);
      expect(engine.urls, [a.url]);

      await queue.resume();
      await _until(queue, (s) => _count(s, QueueStatus.done) == 2);
      expect(engine.urls, [a.url, a.url, b.url]);
    },
  );

  test(
    'pause lets the active reap finish and resume dispatches the next',
    () async {
      final gate = Completer<void>();
      final engine = _Engine(gates: {1: gate});
      final queue = _queue(engine, _Clock());
      final a = _video(1);
      final b = _video(2);
      await queue.addAll([a, b], _settings);
      await _until(queue, (s) => s.items.first.progress != null);
      await queue.pause();
      gate.complete();
      final paused = await _until(
        queue,
        (s) => _count(s, QueueStatus.done) == 1,
      );
      expect(paused.isPaused, isTrue);
      expect(paused.items.last.status, QueueStatus.waiting);
      expect(engine.urls, [a.url]);

      await queue.resume();
      await _until(queue, (s) => _count(s, QueueStatus.done) == 2);
      expect(engine.urls, [a.url, b.url]);
    },
  );

  test(
    'hold lets the active reap finish, is not persisted and release continues',
    () async {
      final gate = Completer<void>();
      final engine = _Engine(gates: {1: gate});
      final store = MemoryStore();
      final queue = _queue(engine, _Clock(), store: store);
      final a = _video(1);
      final b = _video(2);
      await queue.addAll([a, b], _settings);
      await _until(queue, (s) => s.items.first.progress != null);
      await queue.setHeld(true);
      gate.complete();
      final held = await _until(queue, (s) => _count(s, QueueStatus.done) == 1);
      expect(held.isPaused, isFalse);
      expect(queue.isHeld, isTrue);
      expect(held.items.last.status, QueueStatus.waiting);
      expect(engine.urls, [a.url]);

      final saved = (await store.read('queue.v1'))!;
      expect(saved, contains('"isPaused":false'));
      expect(saved, isNot(contains('held')));

      await queue.setHeld(false);
      await _until(queue, (s) => _count(s, QueueStatus.done) == 2);
      expect(engine.urls, [a.url, b.url]);
    },
  );

  test(
    'retry clears a failed item and clearDone preserves other items',
    () async {
      const unavailable = GleanerError(ErrorCode.unavailable);
      final engine = _Engine(errors: {1: unavailable, 2: unavailable});
      final queue = _queue(engine, _Clock());
      final ids = await queue.addAll([_video(1), _video(2)], _settings);
      await _until(queue, (s) => _count(s, QueueStatus.failed) == 2);
      await queue.retry(ids.first);
      final done = await _until(queue, (s) => _count(s, QueueStatus.done) == 1);
      expect(done.items.first.error, isNull);
      expect(done.items.first.reap, isNotNull);

      await queue.clearDone();
      expect(queue.current.items.single.id, ids.last);
      expect(queue.current.items.single.status, QueueStatus.failed);
      await queue.remove(ids.last);
      expect(queue.current.items, isEmpty);
    },
  );

  test(
    'restart restores running as waiting and drops completed reap payloads',
    () async {
      final gate = Completer<void>();
      final store = MemoryStore();
      final original = _queue(
        _Engine(gates: {2: gate}),
        _Clock(),
        store: store,
      );
      final ids = await original.addAll([_video(1), _video(2)], _settings);
      await _until(original, (s) => s.runningIndex == 1);
      await original.pause();
      final saved = (await store.read('queue.v1'))!;
      gate.complete();
      await _until(original, (s) => _count(s, QueueStatus.done) == 2);

      final restartedStore = MemoryStore();
      await restartedStore.write('queue.v1', saved);
      final engine = _Engine();
      final restored = _queue(engine, _Clock(), store: restartedStore);
      await restored.load();
      expect(restored.current.isPaused, isTrue);
      expect(restored.current.runningIndex, isNull);
      expect(restored.current.items.map((item) => item.id), ids);
      expect(restored.current.items.map((item) => item.status), [
        QueueStatus.done,
        QueueStatus.waiting,
      ]);
      expect(restored.current.items.every((item) => item.reap == null), isTrue);
      expect(restored.current.items.last.settings.preset, CommentPreset.none);

      await restored.resume();
      await _until(restored, (s) => _count(s, QueueStatus.done) == 2);
      expect(engine.urls, [_video(2).url]);
    },
  );
}
