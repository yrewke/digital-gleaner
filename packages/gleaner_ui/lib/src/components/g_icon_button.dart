import 'package:flutter/material.dart';

import '../icon.dart';
import '../tokens.dart';

class GIconButton extends StatelessWidget {
  const GIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final String icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    return Tooltip(
      message: GTokens.westernDigits(tooltip),
      child: TextButton(
        onPressed: onPressed,
        style:
            TextButton.styleFrom(
              foregroundColor: colors.ink,
              disabledForegroundColor: colors.a1,
              overlayColor: colors.ink,
              minimumSize: GTokens.touchTarget,
              padding: const EdgeInsets.all(GTokens.space6),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(GTokens.radius8),
              ),
            ).copyWith(
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.focused)) return colors.a2;
                if (states.contains(WidgetState.pressed)) return colors.a3;
                if (states.contains(WidgetState.hovered)) return colors.a4;
                return null;
              }),
            ),
        child: GIcon(icon),
      ),
    );
  }
}
