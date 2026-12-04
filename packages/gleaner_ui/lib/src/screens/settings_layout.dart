import 'package:flutter/material.dart';

import '../components/g_icon_button.dart';
import '../strings.dart';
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
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.all(GTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: GTokens.space12,
              children: [
                Row(
                  spacing: GTokens.space8,
                  children: [
                    GIconButton(
                      icon: close ? 'close' : 'chevron-left',
                      tooltip: GStrings.of(context).t(close ? 'close' : 'back'),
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
  );
}
