import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../strings.dart';
import '../tokens.dart';

bool gHasDesktopShortcuts(BuildContext context) =>
    switch (Theme.of(context).platform) {
      TargetPlatform.windows ||
      TargetPlatform.macOS ||
      TargetPlatform.linux => true,
      _ => false,
    };

class GShortcutHint extends StatelessWidget {
  const GShortcutHint(this.label, {super.key, this.inverted = false});

  final String label;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final colors = inverted
        ? GTokens(
            Theme.of(context).brightness == Brightness.dark
                ? Brightness.light
                : Brightness.dark,
          )
        : GTokens.of(context);
    return ExcludeSemantics(
      child: Text(
        label,
        textDirection: TextDirection.ltr,
        style: TextStyle(color: colors.a1, fontSize: GTokens.space16),
      ),
    );
  }
}

class GActionShortcuts extends StatelessWidget {
  const GActionShortcuts({
    super.key,
    this.onEnter,
    this.onEscape,
    this.autofocus = true,
    required this.child,
  });

  final VoidCallback? onEnter;
  final VoidCallback? onEscape;
  final bool autofocus;
  final Widget child;

  static Widget forButton(
    BuildContext context,
    String? shortcut,
    VoidCallback? action,
    Widget child,
  ) {
    if (shortcut == null || action == null) return child;
    final strings = GStrings.of(context);
    return GActionShortcuts(
      autofocus: false,
      onEnter: shortcut == strings.t('shortcut.enter') ? action : null,
      onEscape: shortcut == strings.t('shortcut.escape') ? action : null,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!gHasDesktopShortcuts(context) ||
        (onEnter == null && onEscape == null)) {
      return child;
    }
    return CallbackShortcuts(
      bindings: {
        if (!autofocus && onEnter != null) ...{
          _enter: onEnter!,
          _numpadEnter: onEnter!,
        },
        const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false):
            ?onEscape,
      },
      child: autofocus
          ? Focus(
              autofocus: true,
              skipTraversal: true,
              onKeyEvent: (node, event) {
                // A focused control keeps its own Enter action.
                if (node.hasPrimaryFocus &&
                    onEnter != null &&
                    (_enter.accepts(event, HardwareKeyboard.instance) ||
                        _numpadEnter.accepts(
                          event,
                          HardwareKeyboard.instance,
                        ))) {
                  onEnter!();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: child,
            )
          : child,
    );
  }

  static const _enter = SingleActivator(
    LogicalKeyboardKey.enter,
    includeRepeats: false,
  );
  static const _numpadEnter = SingleActivator(
    LogicalKeyboardKey.numpadEnter,
    includeRepeats: false,
  );
}
