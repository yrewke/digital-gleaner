import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'engine.dart';
import 'models.dart';
import 'persistence.dart';
import 'store.dart';

/// States of an item in the reap queue.
enum QueueStatus { waiting, running, done, failed, paused }

/// A video and its current state in the queue.
final class QueueItem {
  const QueueItem._({
    required this.id,
    required this.video,
    required this.settings,
    this.status = QueueStatus.waiting,
    this.progress,
    this.error,
    this.reap,
    int rateRetries = 0,
    int networkRetries = 0,
    DateTime? retryAt,
  }) : _rateRetries = rateRetries,
       _networkRetries = networkRetries,
       _retryAt = retryAt;

  final String id;
  final VideoSummary video;
  final ReapSettings settings;
  final QueueStatus status;
  final ReapProgress? progress;
  final GleanerError? error;
  final Reap? reap;
  final int _rateRetries;
  final int _networkRetries;
  final DateTime? _retryAt;

  QueueItem _transition(
    QueueStatus status, {
    ReapProgress? progress,
    GleanerError? error,
    Reap? reap,
    int? rateRetries,
    int? networkRetries,
    DateTime? retryAt,
  }) => QueueItem._(
    id: id,
    video: video,
    settings: settings,
    status: status,
    progress: progress,
    error: error,
    reap: reap,
    rateRetries: rateRetries ?? _rateRetries,
    networkRetries: networkRetries ?? _networkRetries,
    retryAt: retryAt,
  );

  factory QueueItem._fromJson(Map<String, dynamic> json) {
    final status = QueueStatus.values.byName(json['status'] as String);
    final error = json['error'] as Map<String, dynamic>?;
    final retryAfter = error?['retryAfterUs'] as int?;
    final retryAt = json['retryAt'] as String?;
    return QueueItem._(
      id: json['id'] as String,
      video: videoSummaryFromJson(json['video'] as Map<String, dynamic>),
      settings: reapSettingsFromJson(json['settings'] as Map<String, dynamic>),
      status: status == QueueStatus.running ? QueueStatus.waiting : status,
      error: error == null
          ? null
          : GleanerError(
              ErrorCode.values.byName(error['code'] as String),
              platform: error['platform'] as String?,
              retryAfter: retryAfter == null
                  ? null
                  : Duration(microseconds: retryAfter),
              detail: error['detail'] as String?,
            ),
      rateRetries: json['rateRetries'] as int,
      networkRetries: json['networkRetries'] as int,
      retryAt: retryAt == null ? null : DateTime.parse(retryAt),
    );
  }

  Map<String, Object?> _toJson() {
    final failure = error;
    return {
      'id': id,
      'video': videoSummaryToJson(video),
      'settings': reapSettingsToJson(settings),
      'status': status.name,
      'error': failure == null
          ? null
          : {
              'code': failure.code.name,
              'platform': failure.platform,
              'retryAfterUs': failure.retryAfter?.inMicroseconds,
              'detail': failure.detail,
            },
      'rateRetries': _rateRetries,
      'networkRetries': _networkRetries,
      'retryAt': _retryAt?.toIso8601String(),
    };
  }
}

/// An immutable view of queue state.
final class QueueSnapshot {
  QueueSnapshot._(
    List<QueueItem> items,
    this.isPaused,
    Map<String, DateTime> pausedUntil,
  ) : items = List.unmodifiable(items),
      pausedUntil = Map.unmodifiable(pausedUntil) {
    final totals = {for (final status in QueueStatus.values) status: 0};
    int? active;
    for (var i = 0; i < items.length; i++) {
      final status = items[i].status;
      totals[status] = totals[status]! + 1;
      if (status == QueueStatus.running) active = i;
    }
    counts = Map.unmodifiable(totals);
    runningIndex = active;
  }

  final List<QueueItem> items;
  final bool isPaused;
  final Map<String, DateTime> pausedUntil;
  late final Map<QueueStatus, int> counts;
  late final int? runningIndex;
}

/// A single foreground worker. Call [load] when opening the app.
final class ReapQueue {
  /// Uses the supplied engine and store to run and persist the queue.
  ReapQueue({
    required GleanerEngine engine,
    required KeyValueStore store,
    DateTime Function()? now,
    Future<void> Function(Duration)? wait,
    Random? random,
  }) : _engine = engine,
       _store = store,
       _now = now ?? DateTime.now,
       _wait = wait ?? Future<void>.delayed,
       _random = random ?? Random();

  static const _key = 'queue.v1';
  final GleanerEngine _engine;
  final KeyValueStore _store;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _wait;
  final Random _random;
  final _operations = StoreOperations();
  final _changes = StreamController<QueueSnapshot>.broadcast();
  final _items = <QueueItem>[];
  final _platformPauses = <String, DateTime>{};
  final _platformCooldowns = <String, DateTime>{};
  var _nextId = 0;
  var _loaded = false;
  var _paused = false;
  var _held = false;
  var _working = false;
  Completer<void>? _wake;
  StreamIterator<ReapEvent>? _active;
  String? _activeId;

  /// Returns a snapshot of the current queue and active platform pauses.
  QueueSnapshot get current {
    final now = _now();
    return QueueSnapshot._(_items, _paused, {
      for (final entry in _platformPauses.entries)
        if (entry.value.isAfter(now)) entry.key: entry.value,
    });
  }

  /// Emits new queue snapshots as items or dispatch state change.
  Stream<QueueSnapshot> get changes => _changes.stream;

  /// Restores the saved queue and starts dispatching eligible items.
  Future<void> load() => _operations.run(() async {
    await _load();
    _start();
  });

  /// Adds a video to the queue and returns its item ID.
  Future<String> add(VideoSummary video, ReapSettings settings) async =>
      (await addAll([video], settings)).single;

  /// Adds videos to the queue and returns their item IDs.
  Future<List<String>> addAll(
    Iterable<VideoSummary> videos,
    ReapSettings settings,
  ) {
    final batch = List<VideoSummary>.of(videos);
    final request = freezeReapSettings(settings);
    return _operations.run(() async {
      await _load();
      final added = [
        for (final video in batch)
          QueueItem._(id: '${++_nextId}', video: video, settings: request),
      ];
      _items.addAll(added);
      await _save();
      _start();
      return [for (final item in added) item.id];
    });
  }

  /// Pause dispatch. An active reap can finish.
  Future<void> pause() => _edit(() async {
    _paused = true;
    _interruptWait();
  });

  /// Resumes dispatching queued items.
  Future<void> resume() => _edit(() async {
    _paused = false;
  });

  /// Transient hold while the app is not in front. Unlike [pause] it is not
  /// persisted, so a restart never leaves the queue held, and it does not
  /// change [QueueSnapshot.isPaused]. An active reap can finish.
  Future<void> setHeld(bool held) => _edit(() async {
    _held = held;
    if (held) _interruptWait();
  });

  /// Whether dispatch is temporarily held.
  bool get isHeld => _held;

  /// Retries a failed or cancelled item when present.
  Future<void> retry(String id) => _edit(() async {
    final index = _indexOf(id);
    if (index < 0) return;
    final item = _items[index];
    if (item.status == QueueStatus.failed ||
        item.error?.code == ErrorCode.cancelled) {
      _items[index] = item._transition(
        QueueStatus.waiting,
        rateRetries: 0,
        networkRetries: 0,
      );
      _interruptWait();
    }
  });

  /// Moves an item to its final zero-based position without interrupting a reap.
  Future<void> move(String id, int index) => _edit(() async {
    final from = _indexOf(id);
    if (from < 0 || from == index) return;
    RangeError.checkValidIndex(index, _items);
    _items.insert(index, _items.removeAt(from));
    _interruptWait();
  });

  /// Removes an item and cancels its active reap if needed.
  Future<void> remove(String id) => _edit(() async {
    final index = _indexOf(id);
    if (index < 0) return;
    final item = _items.removeAt(index);
    if (_activeId == id) {
      await _active?.cancel();
      _pace(item.video.platform);
    }
    _interruptWait();
  });

  /// Removes completed items from the queue.
  Future<void> clearDone() => _edit(() async {
    _items.removeWhere((item) => item.status == QueueStatus.done);
  });

  Future<void> _edit(Future<void> Function() edit) => _operations.run(() async {
    await _load();
    await edit();
    await _save();
    _start();
  });

  int _indexOf(String id) => _items.indexWhere((item) => item.id == id);

  Future<void> _load() async {
    if (_loaded) return;
    final saved = await _store.read(_key);
    if (saved != null) {
      final json = jsonDecode(saved) as Map<String, dynamic>;
      final items = (json['items'] as List)
          .cast<Map<String, dynamic>>()
          .map(QueueItem._fromJson)
          .toList();
      final pauses = (json['pausedUntil'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(key, DateTime.parse(value as String)),
      );
      _nextId = json['nextId'] as int;
      _paused = json['isPaused'] as bool;
      _items.addAll(items);
      _platformPauses.addAll(pauses);
    }
    _loaded = true;
    _changes.add(current);
  }

  Future<void> _save() async {
    await _store.write(
      _key,
      jsonEncode({
        'nextId': _nextId,
        'isPaused': _paused,
        'pausedUntil': {
          for (final entry in _platformPauses.entries)
            entry.key: entry.value.toIso8601String(),
        },
        'items': [for (final item in _items) item._toJson()],
      }),
    );
    _changes.add(current);
  }

  bool _eligible(QueueItem item) =>
      item.status == QueueStatus.waiting ||
      (item.status == QueueStatus.paused &&
          item.error?.code != ErrorCode.cancelled);

  void _start() {
    if (_working || _paused || _held || !_items.any(_eligible)) return;
    _working = true;
    unawaited(_pump());
  }

  Future<void> _pump() async {
    try {
      while (true) {
        final (item, delay) = await _operations.run(_claim);
        if (item != null) {
          await _runItem(item);
        } else if (delay != null) {
          await delay;
        } else {
          break;
        }
      }
    } catch (error, stack) {
      _paused = true;
      _changes.add(current);
      _changes.addError(error, stack);
    } finally {
      _working = false;
      _start();
    }
  }

  Future<(QueueItem?, Future<void>?)> _claim() async {
    if (_paused || _held) return (null, null);
    final index = _items.indexWhere(_eligible);
    if (index < 0) return (null, null);
    final item = _items[index];
    final platform = item.video.platform;
    final now = _now().toUtc();
    var readyAt = now;
    for (final deadline in [
      item._retryAt,
      _platformPauses[platform],
      _platformCooldowns[platform],
    ]) {
      if (deadline != null && deadline.isAfter(readyAt)) readyAt = deadline;
    }
    if (readyAt.isAfter(now)) {
      final wake = _wake = Completer<void>();
      final delay =
          Future.any<void>([_wait(readyAt.difference(now)), wake.future])
              .whenComplete(() {
                if (identical(_wake, wake)) _wake = null;
              });
      return (null, delay);
    }
    final running = item._transition(QueueStatus.running);
    _items[index] = running;
    try {
      await _save();
    } catch (_) {
      _items[index] = item;
      rethrow;
    }
    return (running, null);
  }

  void _interruptWait() {
    final wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  Future<void> _runItem(QueueItem item) async {
    if (_indexOf(item.id) < 0) return;
    Reap? reap;
    GleanerError? error;
    try {
      final events = _active = StreamIterator(
        _engine.reap(ReapRequest(item.video.url, item.settings)),
      );
      _activeId = item.id;
      while (await events.moveNext()) {
        final event = events.current;
        switch (event) {
          case ReapProgress():
            final index = _indexOf(item.id);
            if (index >= 0) {
              _items[index] = item._transition(
                QueueStatus.running,
                progress: event,
              );
              _changes.add(current);
            }
          case ReapDone():
            reap = event.reap;
        }
      }
    } on GleanerError catch (failure) {
      error = failure;
    } catch (failure) {
      error = GleanerError(ErrorCode.unknown, detail: failure.toString());
    } finally {
      _active = null;
      _activeId = null;
    }
    await _operations.run(() async {
      final index = _indexOf(item.id);
      if (index < 0) return;
      final terminalError = error;
      final result = reap;
      if (terminalError != null || result == null) {
        _items[index] = _fail(
          item,
          terminalError ??
              const GleanerError(ErrorCode.unknown, detail: 'Missing result'),
        );
      } else {
        _pace(item.video.platform);
        _items[index] = item._transition(
          QueueStatus.done,
          progress: _items[index].progress,
          reap: result,
        );
      }
      await _save();
    });
  }

  void _pace(String platform) {
    _platformCooldowns[platform] = _now().toUtc().add(
      Duration(milliseconds: 5000 + _random.nextInt(5001)),
    );
  }

  Duration _backoff(int retries) =>
      Duration(minutes: min(60, 1 << min(6, retries)));

  QueueItem _fail(QueueItem item, GleanerError error) {
    final now = _now().toUtc();
    switch (error.code) {
      case ErrorCode.rateLimited:
        final platform = error.platform ?? item.video.platform;
        final until = now.add(error.retryAfter ?? _backoff(item._rateRetries));
        final existing = _platformPauses[platform];
        if (existing == null || until.isAfter(existing)) {
          _platformPauses[platform] = until;
        }
        return item._transition(
          QueueStatus.paused,
          error: error,
          retryAt: until,
          rateRetries: item._rateRetries + 1,
        );
      case ErrorCode.network when item._networkRetries < 3:
        return item._transition(
          QueueStatus.paused,
          error: error,
          retryAt: now.add(_backoff(item._networkRetries)),
          networkRetries: item._networkRetries + 1,
        );
      case ErrorCode.engineBroken:
        _paused = true;
        return item._transition(QueueStatus.paused, error: error);
      case ErrorCode.cancelled:
        _pace(item.video.platform);
        return item._transition(QueueStatus.paused, error: error);
      default:
        _pace(item.video.platform);
        return item._transition(QueueStatus.failed, error: error);
    }
  }
}
