import 'package:flutter/material.dart';

import '../tokens.dart';

class GThumb extends StatelessWidget {
  const GThumb({
    super.key,
    this.image,
    this.duration,
    this.width = 112,
    this.height = 63,
  });

  final ImageProvider? image;
  final String? duration;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(GTokens.radius8),
        child: ColoredBox(
          color: colors.a4,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (image case final provider?)
                Image(
                  image: provider,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.expand(),
                ),
              if (duration != null)
                PositionedDirectional(
                  bottom: GTokens.space4,
                  end: GTokens.space4,
                  start: GTokens.space4,
                  child: Align(
                    alignment: AlignmentDirectional.bottomEnd,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.bg,
                        borderRadius: const BorderRadius.all(GTokens.radius4),
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: GTokens.space4,
                        ),
                        child: Text(
                          GTokens.westernDigits(duration!),
                          textDirection: TextDirection.ltr,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
