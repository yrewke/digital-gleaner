import 'package:flutter/material.dart';

import '../icon.dart';
import '../tokens.dart';
import 'g_corner_ticks.dart';
import 'g_selection_cursor.dart';

class GOptionRow extends StatelessWidget {
  const GOptionRow({
    super.key,
    this.icon,
    required this.label,
    this.hint,
    this.trailing,
    this.selected,
  });

  final String? icon;
  final String label;
  final String? hint;
  final Widget? trailing;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    final type = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      child: GCornerTicks(
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: GTokens.space14,
          horizontal: GTokens.space6,
        ),
        child: Row(
          spacing: GTokens.space12,
          children: [
            if (selected != null) GSelectionCursor(selected: selected!),
            if (icon != null) GIcon(icon!),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    GTokens.westernDigits(label),
                    style: selected == false
                        ? type.bodyMedium?.copyWith(color: colors.a1)
                        : type.bodyMedium,
                  ),
                  if (hint != null)
                    Text(
                      GTokens.westernDigits(hint!),
                      style: type.bodySmall?.copyWith(color: colors.a1),
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
