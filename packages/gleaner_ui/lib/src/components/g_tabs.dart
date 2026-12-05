import 'package:flutter/material.dart';

import '../theme.dart';
import '../tokens.dart';
import 'g_stepped_border.dart';

class GTabs extends StatelessWidget {
  const GTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.counts,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final List<int?>? counts;

  @override
  Widget build(BuildContext context) {
    assert(selectedIndex >= 0 && selectedIndex < labels.length);
    assert(counts == null || counts!.length == labels.length);
    final colors = GTokens.of(context);
    final tabs = [
      for (var index = 0; index < labels.length; index++)
        Semantics(
          selected: index == selectedIndex,
          child: TextButton(
            onPressed: () => onChanged(index),
            style: TextButton.styleFrom(
              foregroundColor: index == selectedIndex ? colors.bg : colors.a1,
              backgroundColor: index == selectedIndex ? colors.ink : null,
              minimumSize: GTokens.touchTarget,
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: GTokens.space6,
                horizontal: GTokens.space12,
              ),
              textStyle: Theme.of(context).textTheme.bodyMedium,
              shape: const GSteppedBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: GTokens.space6,
              children: [
                Flexible(child: Text(GTokens.westernDigits(labels[index]))),
                if (counts?[index] case final count?)
                  Opacity(
                    opacity: .7,
                    child: Text(
                      '$count',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: GleanerTheme.latin,
                        package: 'gleaner_ui',
                        fontSize: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
    ];
    final labelSize = Theme.of(context).textTheme.bodyMedium?.fontSize ?? 14;
    if (MediaQuery.textScalerOf(context).scale(labelSize) >= labelSize * 1.5) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(spacing: GTokens.space4, children: tabs),
      );
    }
    return Wrap(
      spacing: GTokens.space4,
      runSpacing: GTokens.space4,
      children: tabs,
    );
  }
}
