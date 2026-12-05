import 'dart:async';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:test/test.dart';

const _settings = ReapSettings(preset: CommentPreset.none);

VideoSummary _video(int index, {String platform = 'youtube'}) {
  final id = 'gleaner${index.toString().padLeft(4, '0')}';
  return VideoSummary(
    id: id,
    url: switch (platform) {
      'tiktok' => 'https://www.tiktok.com/@gleaner-example/video/$index',
      'x' => 'https://x.com/gleaner-example/status/$index',
      _ => 'https://www.youtube.com/watch?v=$id',
    },
    platform: platform,
    title: 'Video $index',
  );
}

final class _Clock {
  var now = DateTime.utc(2026, 12, 4);
  final waits = <Duration>[];

  Future<void> wait(Duration duration) async {
    waits.add(duration);
    now = now.add(duration);
  }
}

final class _Engine extends FakeGleanerEngine {
  _Engine({this.errors = const {}, this.gates = const {}, this.onStart})
    : super(step: Duration.zero);

  final Map<int, GleanerError> errors;
  final Map<int, Completer<void>> gates;
  final void Function(int attempt)? onStart;
  final urls = <String>[];
  var active = 0;
  var peakActive = 0;

  @override
  Stream<ReapEvent> reap(ReapRequest request) async* {
    urls.add(request.url);
    final attempt = urls.length;
    peakActive = max(++active, peakActive);
    try {
      onStart?.call(attempt);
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

ReapQueue _timedQueue(_Engine engine, FakeAsync time, {MemoryStore? store}) =>
    ReapQueue(
      engine: engine,
      store: store ?? MemoryStore(),
      now: time.getClock(DateTime.utc(2026, 12, 4)).now,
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

bool _isTerminal(QueueItem item) =>
    item.status == QueueStatus.done ||
    item.status == QueueStatus.failed ||
    item.error?.code == ErrorCode.cancelled;

void main() {
  test('settles 500 mixed-platform jobs with seeded failures and pauses', () {
    fakeAsync((time) {
      final random = Random(21);
      const platforms = ['youtube', 'tiktok', 'x'];
      final videos = [
        for (var i = 1; i <= 500; i++)
          _video(i, platform: platforms[(i - 1) % platforms.length]),
      ]..shuffle(random);
      const network = GleanerError(ErrorCode.network);
      const unavailable = GleanerError(ErrorCode.unavailable);
      const cancelled = GleanerError(ErrorCode.cancelled);
      final plans = <List<GleanerError?>>[
        for (final video in videos)
          switch (random.nextInt(8)) {
            0 => [network, network, network, network],
            1 => [network, null],
            2 => [
              GleanerError(
                ErrorCode.rateLimited,
                platform: video.platform,
                retryAfter: Duration(seconds: 1 + random.nextInt(20)),
              ),
              null,
            ],
            3 => [unavailable],
            4 => [cancelled],
            _ => [null],
          },
      ];
      final errors = <int, GleanerError>{};
      final pauseAt = <int>{};
      final expectedUrls = <String>[];
      for (var i = 0; i < videos.length; i++) {
        for (final error in plans[i]) {
          expectedUrls.add(videos[i].url);
          if (error != null) errors[expectedUrls.length] = error;
        }
        if (random.nextInt(12) == 0) pauseAt.add(expectedUrls.length);
      }
      expect(errors.values.map((error) => error.code).toSet(), {
        ErrorCode.network,
        ErrorCode.rateLimited,
        ErrorCode.unavailable,
        ErrorCode.cancelled,
      });
      expect(pauseAt, isNotEmpty);

      final starts = <Duration>[];
      final resumed = <int>[];
      late final ReapQueue queue;
      final engine = _Engine(
        errors: errors,
        onStart: (attempt) {
          starts.add(time.elapsed);
          if (pauseAt.contains(attempt)) {
            unawaited(queue.pause());
            Timer(const Duration(seconds: 2), () {
              expect(queue.current.isPaused, isTrue);
              expect(starts, hasLength(attempt));
              expect(queue.current.runningIndex, isNull);
              resumed.add(attempt);
              unawaited(queue.resume());
            });
          }
        },
      );
      queue = _timedQueue(engine, time);
      final terminalStates = <String, (QueueStatus, ErrorCode?)>{};
      final subscription = queue.changes.listen((snapshot) {
        for (final item in snapshot.items) {
          final state = (item.status, item.error?.code);
          if (_isTerminal(item)) {
            terminalStates.putIfAbsent(item.id, () => state);
          }
          final terminal = terminalStates[item.id];
          if (terminal != null && terminal != state) {
            fail('Queue item ${item.id} left terminal state $terminal');
          }
        }
      });

      late final List<String> ids;
      unawaited(queue.addAll(videos, _settings).then((value) => ids = value));
      time.elapse(const Duration(days: 3));

      expect(resumed, orderedEquals(pauseAt));
      expect(engine.urls, expectedUrls);
      expect(engine.peakActive, 1);
      expect(ids.toSet(), hasLength(500));
      expect(terminalStates.keys.toSet(), ids.toSet());
      final items = queue.current.items;
      expect(items.map((item) => item.id), ids);
      final lastFinish = <String, Duration>{};
      var attempt = 0;
      for (var i = 0; i < videos.length; i++) {
        final video = videos[i];
        final item = items[i];
        final plan = plans[i];
        final finalError = plan.last?.code;
        expect(item.video.id, video.id);
        expect(item.error?.code, finalError, reason: video.url);
        expect(item.status, switch (finalError) {
          null => QueueStatus.done,
          ErrorCode.cancelled => QueueStatus.paused,
          _ => QueueStatus.failed,
        }, reason: video.url);

        final previous = lastFinish[video.platform];
        if (previous != null) {
          final gap = starts[attempt] - previous;
          expect(gap, greaterThanOrEqualTo(const Duration(seconds: 5)));
          if (videos[i - 1].platform == video.platform) {
            expect(gap, lessThanOrEqualTo(const Duration(seconds: 10)));
          }
        }
        for (var retry = 0; retry < plan.length - 1; retry++) {
          final expected =
              plan[retry]!.retryAfter ?? Duration(minutes: 1 << retry);
          expect(
            starts[attempt + 1] - starts[attempt],
            expected,
            reason: video.url,
          );
          attempt++;
        }
        lastFinish[video.platform] = starts[attempt++];
      }
      unawaited(subscription.cancel());
    });
  });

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
    () {
      fakeAsync((time) {
        final gate = Completer<void>();
        final engine = _Engine(gates: {1: gate});
        final store = MemoryStore();
        final queue = _timedQueue(engine, time, store: store);
        final a = _video(1);
        final b = _video(2);
        unawaited(queue.addAll([a, b], _settings));
        time.flushMicrotasks();
        expect(queue.current.items.first.progress, isNotNull);

        unawaited(queue.setHeld(true));
        time.flushMicrotasks();
        gate.complete();
        time.elapse(const Duration(minutes: 1));
        final held = queue.current;
        expect(held.isPaused, isFalse);
        expect(queue.isHeld, isTrue);
        expect(held.items.map((item) => item.status), [
          QueueStatus.done,
          QueueStatus.waiting,
        ]);
        expect(engine.urls, [a.url]);

        unawaited(
          store.read('queue.v1').then((saved) {
            expect(saved, contains('"isPaused":false'));
            expect(saved, isNot(contains('held')));
          }),
        );
        unawaited(queue.setHeld(false));
        time.flushMicrotasks();
        expect(queue.isHeld, isFalse);
        expect(_count(queue.current, QueueStatus.done), 2);
        expect(engine.urls, [a.url, b.url]);
      });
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

  test(
    'restart from the same store preserves active rate limits and order',
    () {
      fakeAsync((time) {
        const retryAfter = Duration(seconds: 20);
        const elapsedBeforeKill = Duration(seconds: 7);
        const oneTick = Duration(milliseconds: 1);
        final finished = _video(1);
        final limited = _video(2, platform: 'tiktok');
        final interrupted = _video(3, platform: 'x');
        final waiting = _video(4, platform: limited.platform);
        final last = _video(5);
        final store = MemoryStore();
        final originalEngine = _Engine(
          errors: {
            2: const GleanerError(
              ErrorCode.rateLimited,
              retryAfter: retryAfter,
            ),
          },
          // Leave the old worker suspended to model a process kill.
          gates: {3: Completer<void>()},
        );
        final original = _timedQueue(originalEngine, time, store: store);
        late final List<String> ids;
        unawaited(
          original
              .addAll([
                finished,
                limited,
                interrupted,
                waiting,
                last,
              ], _settings)
              .then((value) => ids = value),
        );
        time.flushMicrotasks();
        final deadline = original.current.pausedUntil[limited.platform];
        expect(deadline, DateTime.utc(2026, 12, 4).add(retryAfter));
        expect(originalEngine.urls, [finished.url, limited.url]);

        unawaited(original.move(ids[2], 1));
        unawaited(original.move(ids[3], 2));
        time.elapse(elapsedBeforeKill);
        final expectedIds = [ids[0], ids[2], ids[3], ids[1], ids[4]];
        expect(original.current.items.map((item) => item.id), expectedIds);
        expect(original.current.items.map((item) => item.status), [
          QueueStatus.done,
          QueueStatus.running,
          QueueStatus.waiting,
          QueueStatus.paused,
          QueueStatus.waiting,
        ]);
        expect(originalEngine.urls, [
          finished.url,
          limited.url,
          interrupted.url,
        ]);

        final engine = _Engine();
        final restored = _timedQueue(engine, time, store: store);
        QueueSnapshot? loaded;
        final subscription = restored.changes.listen((snapshot) {
          loaded ??= snapshot;
        });
        unawaited(restored.load());
        time.flushMicrotasks();
        expect(loaded!.items.map((item) => item.id), expectedIds);
        expect(loaded!.items.map((item) => item.status), [
          QueueStatus.done,
          QueueStatus.waiting,
          QueueStatus.waiting,
          QueueStatus.paused,
          QueueStatus.waiting,
        ]);
        expect(loaded!.items[3].error?.retryAfter, retryAfter);
        expect(loaded!.pausedUntil, {limited.platform: deadline});
        expect(engine.urls, [interrupted.url]);

        time.elapse(retryAfter - elapsedBeforeKill - oneTick);
        expect(engine.urls, [interrupted.url]);
        time.elapse(oneTick);
        expect(engine.urls, [interrupted.url, waiting.url]);
        time.elapse(const Duration(seconds: 10));
        expect(engine.urls, [
          interrupted.url,
          waiting.url,
          limited.url,
          last.url,
        ]);
        expect(restored.current.items.map((item) => item.id), expectedIds);
        expect(_count(restored.current, QueueStatus.done), expectedIds.length);
        expect(restored.current.pausedUntil, isEmpty);
        expect(originalEngine.urls, [
          finished.url,
          limited.url,
          interrupted.url,
        ]);
        unawaited(subscription.cancel());
      });
    },
  );

  test('moves and removes by ID while a reap is running', () {
    fakeAsync((time) {
      final firstGate = Completer<void>();
      final nextGate = Completer<void>();
      final engine = _Engine(gates: {1: firstGate, 2: nextGate});
      final queue = _timedQueue(engine, time);
      final videos = [for (var i = 1; i <= 5; i++) _video(i)];
      late final List<String> ids;
      unawaited(queue.addAll(videos, _settings).then((value) => ids = value));
      time.flushMicrotasks();
      expect(queue.current.items.map((item) => item.id), ids);
      expect(engine.urls, [videos[0].url]);

      unawaited(expectLater(queue.move(ids[3], ids.length), throwsRangeError));
      time.flushMicrotasks();
      expect(queue.current.items.map((item) => item.id), ids);

      unawaited(queue.move(ids[3], 0));
      unawaited(queue.remove(ids[1]));
      time.flushMicrotasks();
      expect(queue.current.items.map((item) => item.id), [
        ids[3],
        ids[0],
        ids[2],
        ids[4],
      ]);
      expect(queue.current.runningIndex, 1);
      expect(engine.urls, [videos[0].url]);

      firstGate.complete();
      time.elapse(const Duration(seconds: 10));
      expect(engine.urls, [videos[0].url, videos[3].url]);
      expect(queue.current.items.first.status, QueueStatus.running);
      unawaited(queue.remove(ids[3]));
      time.flushMicrotasks();
      nextGate.complete();
      time.elapse(const Duration(seconds: 20));
      expect(queue.current.items.map((item) => item.id), [
        ids[0],
        ids[2],
        ids[4],
      ]);
      expect(_count(queue.current, QueueStatus.done), 3);
      expect(engine.urls, [
        videos[0].url,
        videos[3].url,
        videos[2].url,
        videos[4].url,
      ]);
      expect(engine.active, 0);
      expect(engine.peakActive, 1);
    });
  });
}
