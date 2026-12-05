import 'dart:async';

import 'package:flutter/material.dart';

import '../tokens.dart';

class GSelectionCursor extends StatefulWidget {
  const GSelectionCursor({super.key, this.selected = true});

  final bool selected;

  @override
  State<GSelectionCursor> createState() => _GSelectionCursorState();
}

class _GSelectionCursorState extends State<GSelectionCursor> {
  Timer? _timer;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateTimer();
  }

  @override
  void didUpdateWidget(GSelectionCursor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _updateTimer();
  }

  void _updateTimer() {
    _timer?.cancel();
    _visible = true;
    if (widget.selected &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled) {
      _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        setState(() => _visible = !_visible);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: GTokens.space10,
    height: GTokens.cursorHeight,
    child: widget.selected && _visible
        ? ColoredBox(color: GTokens.of(context).ink)
        : null,
  );
}
