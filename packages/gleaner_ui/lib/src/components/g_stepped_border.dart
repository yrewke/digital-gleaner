import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';

class GSteppedBorder extends OutlinedBorder {
  const GSteppedBorder({super.side});

  @override
  GSteppedBorder copyWith({BorderSide? side}) =>
      GSteppedBorder(side: side ?? this.side);

  @override
  ShapeBorder scale(double t) => GSteppedBorder(side: side.scale(t));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.strokeInset), GTokens.space4 - side.strokeInset);

  Path _path(Rect rect, [double step = GTokens.space4]) {
    if (rect.isEmpty) return Path();
    final d = math.max(0.0, math.min(step, rect.shortestSide / 2));
    final Rect(:left, :top, :right, :bottom) = rect;
    return Path()
      ..moveTo(left + d, top)
      ..lineTo(right - d, top)
      ..lineTo(right - d, top + d)
      ..lineTo(right, top + d)
      ..lineTo(right, bottom - d)
      ..lineTo(right - d, bottom - d)
      ..lineTo(right - d, bottom)
      ..lineTo(left + d, bottom)
      ..lineTo(left + d, bottom - d)
      ..lineTo(left, bottom - d)
      ..lineTo(left, top + d)
      ..lineTo(left + d, top + d)
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    final outer = getOuterPath(rect);
    if (side.width == 0) {
      canvas.drawPath(outer, side.toPaint());
      return;
    }
    canvas.drawPath(
      Path.combine(PathOperation.difference, outer, getInnerPath(rect)),
      Paint()..color = side.color,
    );
  }
}
