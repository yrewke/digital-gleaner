import 'package:flutter/material.dart';

import '../icon.dart';
import '../strings.dart';
import '../theme.dart';
import '../tokens.dart';

class GBadge extends StatelessWidget {
  const GBadge({
    super.key,
    required this.icon,
    required this.label,
    required this.count,
  });

  final String icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    final type = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: colors.ink, width: GTokens.space2),
      ),
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: GTokens.space2,
        horizontal: GTokens.space8,
      ),
      child: Wrap(
        spacing: GTokens.space6,
        runSpacing: GTokens.space2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            width: GTokens.badgeIconSize,
            height: GTokens.badgeIconSize,
            color: colors.ink,
            alignment: AlignmentDirectional.center,
            child: DefaultTextStyle.merge(
              style: TextStyle(color: colors.bg),
              child: GIcon(icon, size: GTokens.space16),
            ),
          ),
          Text(GTokens.westernDigits(label), style: type.bodySmall),
          Text(
            GStrings.of(context).groupedCount(count),
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontFamily: GleanerTheme.latin,
              package: 'gleaner_ui',
              fontSize: GTokens.space16,
              color: colors.a1,
            ),
          ),
        ],
      ),
    );
  }
}
