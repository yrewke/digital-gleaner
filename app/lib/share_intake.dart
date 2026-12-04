import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import 'routes.dart';

class ShareIntake extends StatefulWidget {
  const ShareIntake({super.key, required this.navigator, required this.child});

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  State<ShareIntake> createState() => _ShareIntakeState();
}

class _ShareIntakeState extends State<ShareIntake> {
  StreamSubscription<List<SharedMediaFile>>? _subscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_listen());
    });
  }

  Future<void> _listen() async {
    final receiver = ReceiveSharingIntent.instance;
    try {
      _subscription = receiver.getMediaStream().listen(_open, onError: _report);
      final initial = await receiver.getInitialMedia();
      if (!mounted) return;
      _open(initial);
      await receiver.reset();
    } catch (error, stack) {
      _report(error, stack);
    }
  }

  void _open(List<SharedMediaFile> items) {
    if (!mounted) return;
    for (final item in items) {
      if (item.type != SharedMediaType.text &&
          item.type != SharedMediaType.url) {
        continue;
      }
      final url = extractUrl(item.path);
      if (url == null) continue;
      widget.navigator.currentState?.pushNamed<void>(
        videoRoute,
        arguments: url,
      );
      return;
    }
  }

  void _report(Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'share intake',
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
