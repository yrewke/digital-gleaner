import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../strings.dart';
import '../tokens.dart';

class GBar extends StatelessWidget {
  const GBar({super.key, required this.fraction, this.segments = 20})
    : assert(segments > 0);

  final double fraction;
  final int segments;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    final progress = fraction.clamp(0.0, 1.0);
    final active = (progress * segments).round();
    return Semantics(
      role: SemanticsRole.progressBar,
      label: GStrings.of(context).t('a11y.progress'),
      minValue: '0',
      maxValue: '100',
      value: '${(progress * 100).round()}%',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gap = math.min(
            GTokens.space2,
            constraints.maxWidth / (segments * 2),
          );
          return Row(
            spacing: gap,
            children: [
              for (var index = 0; index < segments; index++)
                Expanded(
                  child: ColoredBox(
                    color: index < active ? colors.ink : colors.a3,
                    child: const SizedBox(height: GTokens.space10),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
