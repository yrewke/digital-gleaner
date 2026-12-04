import 'package:flutter/material.dart';

import '../tokens.dart';

class GToggle extends StatelessWidget {
  const GToggle({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    return Semantics(
      label: GTokens.westernDigits(label),
      toggled: value,
      enabled: onChanged != null,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      excludeSemantics: true,
      child: TextButton(
        onPressed: onChanged == null ? null : () => onChanged!(!value),
        style: TextButton.styleFrom(
          minimumSize: GTokens.touchTarget,
          padding: EdgeInsets.zero,
          overlayColor: colors.ink,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(GTokens.pill),
          ),
        ),
        child: Container(
          width: 40,
          height: 22,
          alignment: value
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: GTokens.space3),
          decoration: BoxDecoration(
            color: value ? colors.ink : null,
            border: Border.all(color: value ? colors.ink : colors.a2),
            borderRadius: const BorderRadius.all(GTokens.pill),
          ),
          child: SizedBox.square(
            dimension: 14,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? colors.bg : colors.a1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
