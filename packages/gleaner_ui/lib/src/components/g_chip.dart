import 'package:flutter/material.dart';

import '../icon.dart';
import '../tokens.dart';

class GChip extends StatelessWidget {
  const GChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.pressed = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool pressed;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    return Semantics(
      selected: pressed,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: pressed ? colors.bg : colors.a1,
          backgroundColor: pressed
              ? colors.ink
              : colors.bg.withValues(alpha: 0),
          minimumSize: GTokens.touchTarget,
          padding: const EdgeInsets.symmetric(
            vertical: GTokens.space4,
            horizontal: GTokens.space12,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(GTokens.pill),
          ),
          side: BorderSide(color: pressed ? colors.ink : colors.a2),
          textStyle: Theme.of(context).textTheme.labelMedium,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: GTokens.space4,
          children: [
            if (icon != null) GIcon(icon!, size: 16),
            Flexible(child: Text(GTokens.westernDigits(label))),
          ],
        ),
      ),
    );
  }
}
