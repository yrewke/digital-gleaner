import 'package:flutter/material.dart';

import '../tokens.dart';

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
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.a2),
        borderRadius: const BorderRadius.all(GTokens.radius8),
      ),
      position: DecorationPosition.foreground,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(GTokens.radius8),
        child: Row(
          children: [
            for (var index = 0; index < labels.length; index++)
              Expanded(
                child: Semantics(
                  selected: index == selectedIndex,
                  child: TextButton(
                    onPressed: () => onChanged(index),
                    style: TextButton.styleFrom(
                      foregroundColor: index == selectedIndex
                          ? colors.bg
                          : colors.a1,
                      backgroundColor: index == selectedIndex
                          ? colors.ink
                          : null,
                      minimumSize: GTokens.touchTarget,
                      padding: const EdgeInsets.symmetric(
                        vertical: GTokens.space6,
                        horizontal: GTokens.space12,
                      ),
                      shape: const RoundedRectangleBorder(),
                      textStyle: Theme.of(context).textTheme.bodyMedium,
                    ),
                    child: Text(
                      GTokens.westernDigits(labels[index]),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
