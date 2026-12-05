import 'package:flutter/material.dart';

import '../strings.dart';
import '../tokens.dart';
import 'g_selection_cursor.dart';

class GTypewriter extends StatelessWidget {
  const GTypewriter(this.text, {super.key, this.style, this.maxLines});

  final String text;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final full = GTokens.westernDigits(text);
    final direction = GStrings.contentDirection(context, full);
    if (MediaQuery.disableAnimationsOf(context) || full.isEmpty) {
      return Text(
        full,
        style: style,
        textDirection: direction,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      );
    }
    final letters = full.characters;
    return Semantics(
      label: full,
      textDirection: direction,
      excludeSemantics: true,
      child: Stack(
        children: [
          Opacity(
            opacity: 0,
            child: Text(
              full,
              style: style,
              textDirection: direction,
              maxLines: maxLines,
              overflow: maxLines == null ? null : TextOverflow.ellipsis,
            ),
          ),
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(full),
              tween: Tween(begin: 0.0, end: letters.length.toDouble()),
              duration: Duration(milliseconds: letters.length * 70),
              builder: (context, frame, _) => frame >= letters.length
                  ? Text(
                      full,
                      style: style,
                      textDirection: direction,
                      maxLines: maxLines,
                      overflow: maxLines == null ? null : TextOverflow.ellipsis,
                    )
                  : Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: letters.take(frame.floor()).toString(),
                          ),
                          if (frame < letters.length)
                            const WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: GSelectionCursor(),
                            ),
                        ],
                      ),
                      style: style,
                      textDirection: direction,
                      maxLines: maxLines,
                      overflow: maxLines == null ? null : TextOverflow.ellipsis,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
