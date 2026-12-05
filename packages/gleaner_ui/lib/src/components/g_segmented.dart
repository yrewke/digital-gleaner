import 'package:flutter/material.dart';

import '../tokens.dart';
import 'g_selection_cursor.dart';

class GSegmented extends StatelessWidget {
  const GSegmented({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    assert(selectedIndex >= 0 && selectedIndex < labels.length);
    final colors = GTokens.of(context);
    return Row(
      children: [
        for (var index = 0; index < labels.length; index++)
          Expanded(
            child: Semantics(
              selected: index == selectedIndex,
              child: TextButton(
                onPressed: () => onChanged(index),
                style: TextButton.styleFrom(
                  foregroundColor: index == selectedIndex
                      ? colors.ink
                      : colors.a1,
                  minimumSize: GTokens.touchTarget,
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: GTokens.space6,
                    horizontal: GTokens.space4,
                  ),
                  shape: const RoundedRectangleBorder(),
                  textStyle: Theme.of(context).textTheme.bodyMedium,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: GTokens.space4,
                  children: [
                    GSelectionCursor(selected: index == selectedIndex),
                    Flexible(child: Text(GTokens.westernDigits(labels[index]))),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
