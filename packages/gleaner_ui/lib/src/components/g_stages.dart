import 'package:flutter/material.dart';

import '../tokens.dart';

enum GStage { on, run, off }

class GStages extends StatefulWidget {
  const GStages({super.key, required this.stages});

  final List<GStage> stages;

  @override
  State<GStages> createState() => _GStagesState();
}

class _GStagesState extends State<GStages> with SingleTickerProviderStateMixin {
  late final AnimationController _stripe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  void _syncAnimation() {
    if (widget.stages.contains(GStage.run) &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.of(context)) {
      if (!_stripe.isAnimating) _stripe.repeat();
    } else {
      _stripe.reset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(GStages oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  @override
  void dispose() {
    _stripe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: GTokens.space2),
      child: Row(
        spacing: GTokens.space3,
        children: [
          for (final stage in widget.stages)
            Expanded(
              child: SizedBox(
                height: GTokens.space6,
                child: switch (stage) {
                  GStage.on => ColoredBox(color: colors.ink),
                  GStage.off => ColoredBox(color: colors.a3),
                  GStage.run => CustomPaint(
                    painter: _StageStripes(colors.ink, _stripe),
                  ),
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _StageStripes extends CustomPainter {
  _StageStripes(this.ink, this.stripe) : super(repaint: stripe);

  final Color ink;
  final Animation<double> stripe;

  @override
  void paint(Canvas canvas, Size size) {
    const band = GTokens.space4;
    final offset = (stripe.value * 2).floor() * band;
    final paint = Paint()
      ..color = ink
      ..isAntiAlias = false;
    canvas.save();
    canvas.clipRect(Offset.zero & size, doAntiAlias: false);
    for (var x = offset - 2 * band; x < size.width; x += 2 * band) {
      canvas.drawRect(Rect.fromLTWH(x, 0, band, size.height), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StageStripes oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.stripe != stripe;
}
