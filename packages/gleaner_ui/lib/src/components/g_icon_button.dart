import 'package:flutter/material.dart';

import '../icon.dart';
import '../tokens.dart';
import 'g_shortcut.dart';

class GIconButton extends StatelessWidget {
  const GIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.shortcut,
  });

  final String icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final String? shortcut;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    final button = Tooltip(
      message: GTokens.westernDigits(tooltip),
      excludeFromSemantics: true,
      child: TextButton(
        onPressed: onPressed,
        style:
            TextButton.styleFrom(
              foregroundColor: colors.ink,
              disabledForegroundColor: colors.a1,
              overlayColor: colors.ink,
              minimumSize: GTokens.touchTarget,
              padding: const EdgeInsetsDirectional.all(GTokens.space6),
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
        child: Semantics(
          label: GTokens.westernDigits(tooltip),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: GTokens.space4,
            children: [
              GIcon(icon),
              if (shortcut != null && gHasDesktopShortcuts(context))
                GShortcutHint(shortcut!),
            ],
          ),
        ),
      ),
    );
    return GActionShortcuts.forButton(context, shortcut, onPressed, button);
  }
}
