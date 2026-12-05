import 'package:flutter/material.dart';

import '../strings.dart';
import '../tokens.dart';
import 'g_corner_ticks.dart';

class GSheet extends StatelessWidget {
  const GSheet({
    super.key,
    this.label,
    this.horizontalPadding = GTokens.space16,
    required this.children,
  });

  final String? label;
  final double horizontalPadding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    return Material(
      color: colors.bg,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: GCornerTicks(
          padding: EdgeInsetsDirectional.fromSTEB(
            horizontalPadding,
            GTokens.space10,
            horizontalPadding,
            GTokens.space20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: GTokens.space14,
            children: [
              Semantics(
                namesRoute: true,
                label: label ?? GStrings.of(context).t('a11y.sheet'),
                child: Center(
                  child: Container(
                    width: 40,
                    height: GTokens.space4,
                    decoration: BoxDecoration(
                      color: colors.a2,
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                    ),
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
