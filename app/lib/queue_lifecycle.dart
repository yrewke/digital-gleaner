import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_ui/gleaner_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class QueueLifecycle extends StatefulWidget {
  const QueueLifecycle({
    super.key,
    required this.child,
    this.setWakelock = WakelockPlus.toggle,
    this.holdInBackground,
    this.onCompleted,
  });

  final Widget child;
  final void Function(int count, {required bool collection})? onCompleted;
  final Future<void> Function({required bool enable}) setWakelock;

  /// Hold the queue while the app is not in front (D-020). Null means phones
  /// only: the OS may kill a background app there, a desktop keeps running.
  final bool? holdInBackground;

  @override
  State<QueueLifecycle> createState() => _QueueLifecycleState();
}

class _QueueLifecycleState extends State<QueueLifecycle>
    with WidgetsBindingObserver {
  ReapQueue? _queue;
  StreamSubscription<QueueSnapshot>? _subscription;
  var _resumed = false;
  var _awake = false;
  var _done = 0;
  final _collections = <({Set<String> remaining, int count})>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final queue = GleanerScope.of(context).queue;
    if (identical(queue, _queue)) return;
    unawaited(_subscription?.cancel());
    _queue = queue;
    _collections.clear();
    _done = queue.current.counts[QueueStatus.done]!;
    _subscription = queue.changes.listen(_queueChanged, onError: _reportError);
    // Windows may never report a state (D-026): no state means in front.
    didChangeAppLifecycleState(
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final queue = _queue!;
    _resumed = state == AppLifecycleState.resumed;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(queue.setHeld(false).catchError(_reportError));
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        if (widget.holdInBackground ?? (Platform.isAndroid || Platform.isIOS)) {
          unawaited(queue.setHeld(true).catchError(_reportError));
        }
      case AppLifecycleState.inactive:
        break;
    }
    _updateWakelock(queue.current);
  }

  void _queueChanged(QueueSnapshot snapshot) {
    final done = snapshot.counts[QueueStatus.done]!;
    final completed = done > _done && done == snapshot.items.length;
    _done = done;
    _updateWakelock(snapshot);
    if (!_showCompletedCollections(_queue!.current) && completed) {
      widget.onCompleted?.call(done, collection: false);
    }
  }

  bool _showCompletedCollections(QueueSnapshot snapshot) {
    if (_collections.isEmpty) return false;
    final statuses = {for (final item in snapshot.items) item.id: item.status};
    var completed = 0;
    _collections.removeWhere((batch) {
      if (!batch.remaining.every(statuses.containsKey)) return true;
      batch.remaining.removeWhere((id) => statuses[id] == QueueStatus.done);
      if (batch.remaining.isNotEmpty) return false;
      completed += batch.count;
      return true;
    });
    if (completed == 0) return false;
    widget.onCompleted?.call(completed, collection: true);
    return true;
  }

  void _updateWakelock(QueueSnapshot snapshot) {
    _setAwake(
      _resumed &&
          (snapshot.runningIndex != null ||
              (!_queue!.isHeld &&
                  !snapshot.isPaused &&
                  snapshot.counts[QueueStatus.waiting]! > 0)),
    );
  }

  void _setAwake(bool enable) {
    if (_awake == enable) return;
    _awake = enable;
    unawaited(widget.setWakelock(enable: enable).catchError(_reportError));
  }

  void _reportError(Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription?.cancel());
    _setAwake(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<GCollectionQueued>(
    onNotification: (event) {
      _collections.add((remaining: event.ids.toSet(), count: event.ids.length));
      _showCompletedCollections(_queue!.current);
      return true;
    },
    child: widget.child,
  );
}
