import 'package:flutter/material.dart';

import '../tokens.dart';

class GSheet extends StatelessWidget {
  const GSheet({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    const radius = BorderRadius.vertical(top: GTokens.radius24);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border(top: BorderSide(color: colors.a2)),
      ),
      child: Material(
        color: colors.bg,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            GTokens.space16,
            GTokens.space10,
            GTokens.space16,
            GTokens.space20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: GTokens.space14,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: GTokens.space4,
                  decoration: BoxDecoration(
                    color: colors.a2,
                    borderRadius: const BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
