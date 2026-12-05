import 'package:flutter/material.dart';

import '../tokens.dart';

class GCornerTicks extends StatelessWidget {
  const GCornerTicks({
    super.key,
    required this.child,
    this.padding = const EdgeInsetsDirectional.symmetric(
      vertical: GTokens.space14,
      horizontal: GTokens.space4,
    ),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _TickPainter(GTokens.of(context).a2),
    child: Padding(padding: padding, child: child),
  );
}

class _TickPainter extends CustomPainter {
  const _TickPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const arm = GTokens.space10;
    const stroke = GTokens.space2;
    if (size.shortestSide < arm * 2) return;
    final paint = Paint()..color = color;
    for (final x in [0.0, size.width - arm]) {
      for (final y in [0.0, size.height - arm]) {
        canvas.drawRect(
          Rect.fromLTWH(x, y == 0 ? y : y + arm - stroke, arm, stroke),
          paint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x == 0 ? x : x + arm - stroke, y, stroke, arm),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TickPainter oldDelegate) => color != oldDelegate.color;
}
