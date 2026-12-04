import 'package:flutter/material.dart';

import '../tokens.dart';

class GTabs extends StatelessWidget {
  const GTabs({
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
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: index == selectedIndex ? colors.ink : colors.a3,
                      width: index == selectedIndex ? 2 : 1,
                    ),
                  ),
                ),
                child: TextButton(
                  onPressed: () => onChanged(index),
                  style: TextButton.styleFrom(
                    foregroundColor: index == selectedIndex
                        ? colors.ink
                        : colors.a1,
                    minimumSize: GTokens.touchTarget,
                    padding: const EdgeInsets.symmetric(
                      vertical: GTokens.space10,
                    ),
                    textStyle: Theme.of(context).textTheme.bodyMedium,
                    shape: const RoundedRectangleBorder(),
                  ),
                  child: Text(
                    GTokens.westernDigits(labels[index]),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
