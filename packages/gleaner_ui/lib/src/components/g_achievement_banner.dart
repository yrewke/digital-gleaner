import 'dart:async';

import 'package:flutter/material.dart';

import '../strings.dart';
import '../theme.dart';
import '../tokens.dart';

class GAchievementBanner extends StatefulWidget {
  const GAchievementBanner({
    super.key,
    required this.title,
    required this.label,
    required this.count,
  });

  final String title;
  final String label;
  final int count;

  @override
  State<GAchievementBanner> createState() => _GAchievementBannerState();
}

class _GAchievementBannerState extends State<GAchievementBanner> {
  late final Timer _dismiss;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _dismiss = Timer(const Duration(seconds: 5), () {
      setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _dismiss.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final colors = GTokens.of(context);
    final strings = GStrings.of(context);
    final count = widget.count;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    Widget number(int value) => Text(
      strings.groupedCount(value),
      textDirection: TextDirection.ltr,
      style: const TextStyle(
        fontFamily: GleanerTheme.latin,
        package: 'gleaner_ui',
        fontSize: 32,
        height: 1.1,
      ),
    );
    return IgnorePointer(
      child: Semantics(
        liveRegion: true,
        label: [
          widget.title,
          strings.groupedCount(count),
          widget.label,
        ].join(' '),
        excludeSemantics: true,
        child: Material(
          color: colors.bg,
          shape: Border.all(color: colors.ink, width: GTokens.space2),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: GTokens.space10,
              horizontal: GTokens.space14,
            ),
            child: Row(
              spacing: GTokens.space12,
              children: [
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title),
                      if (reducedMotion)
                        number(count)
                      else
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: 30.0),
                          duration: const Duration(milliseconds: 1800),
                          builder: (context, step, _) =>
                              number(count * step.floor() ~/ 30),
                        ),
                    ],
                  ),
                ),
                Flexible(child: Text(widget.label)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
