import 'package:flutter/material.dart';

import '../tokens.dart';

class GStatusRow extends StatelessWidget {
  const GStatusRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.subtitleDirection,
    this.trailing,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final TextDirection? subtitleDirection;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    final type = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: colors.a3),
        borderRadius: const BorderRadius.all(GTokens.radius12),
      ),
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: GTokens.space10,
        horizontal: GTokens.space12,
      ),
      child: Row(
        spacing: GTokens.space12,
        children: [
          if (leading != null) leading!,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(GTokens.westernDigits(title), style: type.bodyMedium),
                if (subtitle != null)
                  Text(
                    GTokens.westernDigits(subtitle!),
                    textDirection: subtitleDirection,
                    style: type.bodySmall?.copyWith(color: colors.a1),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
