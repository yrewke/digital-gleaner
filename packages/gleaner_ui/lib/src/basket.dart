import 'dart:async';
import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import 'strings.dart';
import 'tokens.dart';

const _basket = [
  '................',
  '................',
  '................',
  '................',
  '................',
  '......gggg......',
  '....gggggggg....',
  '..gggggggggggg..',
  '.bbbbbbbbbbbbbb.',
  '.b.b.b.b.b.b.bb.',
  '..bbbbbbbbbbbb..',
  '..b.b.b.b.b.bb..',
  '...bbbbbbbbbb...',
  '...b.b.b.b.bb...',
  '....bbbbbbbb....',
  '................',
];

final _heaps = [
  const <String>[],
  const ['.....gggggg.....'],
  const ['....gggggggg....', '..gggggggggggg..'],
  _basket.sublist(5, 8),
];

List<String> basketAt(int level, int? drop) {
  final heap = _heaps[level];
  final start = 8 - heap.length;
  final top = List.filled(8, '................');
  top.setRange(start, 8, heap);
  if (drop != null && drop >= 0 && drop < start) {
    top[drop] = top[drop].replaceRange(8, 9, 'g');
  }
  return [...top, ..._basket.skip(8)];
}

class PixelBasket extends StatelessWidget {
  const PixelBasket({
    super.key,
    required this.level,
    this.drop,
    this.pixelSize = 2,
  }) : assert(level >= 0 && level <= 3),
       assert(pixelSize > 0);

  final int level;
  final int? drop;
  final double pixelSize;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(16 * pixelSize),
    painter: _BasketPainter(level, drop, pixelSize, GTokens.of(context).ink),
  );
}

class _BasketPainter extends CustomPainter {
  const _BasketPainter(this.level, this.drop, this.pixelSize, this.ink);

  final int level;
  final int? drop;
  final double pixelSize;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final pixel = (size.shortestSide / 16).clamp(0.0, pixelSize).toDouble();
    final paint = Paint()
      ..color = ink
      ..isAntiAlias = false;
    final rows = basketAt(level, drop);
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        if (rows[y][x] != '.') {
          canvas.drawRect(
            Rect.fromLTWH(x * pixel, y * pixel, pixel, pixel),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BasketPainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.drop != drop ||
      oldDelegate.pixelSize != pixelSize ||
      oldDelegate.ink != ink;
}

class PixelBasketLoop extends StatelessWidget {
  const PixelBasketLoop({super.key, this.pixelSize = 2});

  final double pixelSize;

  @override
  Widget build(BuildContext context) => _BasketTicks(
    builder: (tick) {
      final frame = tick % 28;
      final level = frame ~/ 7;
      return PixelBasket(
        level: level,
        drop: tick != 0 && level < 3 ? frame % 7 : null,
        pixelSize: pixelSize,
      );
    },
  );
}

class PixelBasketProgress extends StatelessWidget {
  const PixelBasketProgress({
    super.key,
    required this.fraction,
    this.pixelSize = 2,
  });

  final double fraction;
  final double pixelSize;

  @override
  Widget build(BuildContext context) {
    final progress = fraction.clamp(0.0, 1.0);
    final level = (progress * 3).floor();
    final still = level == 3 || MediaQuery.disableAnimationsOf(context);
    return Semantics(
      role: SemanticsRole.progressBar,
      label: GStrings.of(context).t('a11y.progress'),
      minValue: '0',
      maxValue: '100',
      value: '${(progress * 100).round()}%',
      child: still
          ? PixelBasket(level: level, pixelSize: pixelSize)
          : _BasketTicks(
              builder: (tick) => PixelBasket(
                level: level,
                drop: tick % 7,
                pixelSize: pixelSize,
              ),
            ),
    );
  }
}

class _BasketTicks extends StatefulWidget {
  const _BasketTicks({required this.builder});

  final Widget Function(int tick) builder;

  @override
  State<_BasketTicks> createState() => _BasketTicksState();
}

class _BasketTicksState extends State<_BasketTicks> {
  Timer? _timer;
  var _tick = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.of(context) || MediaQuery.disableAnimationsOf(context)) {
      _timer?.cancel();
      _timer = null;
      _tick = 0;
    } else {
      _timer ??= Timer.periodic(const Duration(milliseconds: 170), (_) {
        setState(() => _tick++);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_tick);
}
