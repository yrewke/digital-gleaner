import 'package:flutter/material.dart';

import '../icon.dart';
import '../tokens.dart';
import 'g_selection_cursor.dart';
import 'g_shortcut.dart';
import 'g_stepped_border.dart';

class GChip extends StatelessWidget {
  const GChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.pressed = false,
    this.icon,
    this.shortcut,
    this.choice = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool pressed;
  final String? icon;
  final String? shortcut;
  final bool choice;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    final chip = Semantics(
      selected: pressed,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: pressed
              ? (choice ? colors.ink : colors.bg)
              : colors.a1,
          disabledForegroundColor: pressed
              ? (choice ? colors.ink : colors.bg)
              : colors.a1,
          backgroundColor: pressed && !choice
              ? colors.ink
              : colors.bg.withValues(alpha: 0),
          minimumSize: GTokens.touchTarget,
          padding: const EdgeInsetsDirectional.symmetric(
            vertical: GTokens.space4,
            horizontal: GTokens.space12,
          ),
          shape: const GSteppedBorder(),
          side: BorderSide(color: pressed ? colors.ink : colors.a2),
          textStyle: Theme.of(context).textTheme.labelMedium,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: GTokens.space4,
          children: [
            if (choice) GSelectionCursor(selected: pressed),
            if (icon != null) GIcon(icon!, size: 16),
            Flexible(child: Text(GTokens.westernDigits(label))),
            if (shortcut != null && gHasDesktopShortcuts(context))
              GShortcutHint(shortcut!, inverted: pressed && !choice),
          ],
        ),
      ),
    );
    return GActionShortcuts.forButton(context, shortcut, onPressed, chip);
  }
}
