import 'package:flutter/material.dart';

import '../components/g_icon_button.dart';
import '../strings.dart';
import '../components/g_shortcut.dart';
import '../components/g_button.dart';
import '../tokens.dart';

class SettingsLayout extends StatelessWidget {
  const SettingsLayout({
    super.key,
    required this.title,
    required this.children,
    this.close = false,
    this.footer,
  });

  final String title;
  final List<Widget> children;
  final bool close;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => GActionShortcuts(
    onEnter: switch (footer) {
      GButton(:final onPressed) => onPressed,
      _ => null,
    },
    onEscape: () => Navigator.of(context).maybePop(),
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(GTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: GTokens.space12,
                children: [
                  Row(
                    spacing: GTokens.space8,
                    children: [
                      GIconButton(
                        icon: close ? 'close' : 'chevron-left',
                        tooltip: GStrings.of(context)
                            .t(close ? 'close' : 'back'),
                        shortcut: GStrings.of(context).t('shortcut.escape'),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                  ?footer,
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
