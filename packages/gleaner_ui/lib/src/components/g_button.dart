import 'package:flutter/material.dart';

import '../icon.dart';
import '../tokens.dart';
import 'g_shortcut.dart';
import 'g_stepped_border.dart';

class GButton extends StatelessWidget {
  const GButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.shortcut,
    this.ghost = false,
    this.wide = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final String? shortcut;
  final bool ghost;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    final button = TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: ghost ? colors.bg.withValues(alpha: 0) : colors.ink,
        foregroundColor: ghost ? colors.ink : colors.bg,
        disabledBackgroundColor: ghost ? null : colors.a3,
        disabledForegroundColor: ghost ? colors.a1 : colors.ink,
        minimumSize: GTokens.touchTarget,
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: GTokens.space10,
          horizontal: GTokens.buttonInset,
        ),
        shape: const GSteppedBorder(),
        side: BorderSide(color: ghost ? colors.a2 : colors.ink),
        textStyle: Theme.of(context).textTheme.titleMedium,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: GTokens.space8,
        children: [
          if (icon != null) GIcon(icon!),
          Flexible(
            child: Text(
              GTokens.westernDigits(label),
              textAlign: TextAlign.center,
            ),
          ),
          if (shortcut != null && gHasDesktopShortcuts(context))
            Padding(
              padding: const EdgeInsetsDirectional.only(start: GTokens.space2),
              child: GShortcutHint(
                shortcut!,
                inverted: !ghost && onPressed != null,
              ),
            ),
        ],
      ),
    );
    return GActionShortcuts.forButton(
      context,
      shortcut,
      onPressed,
      wide ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}
