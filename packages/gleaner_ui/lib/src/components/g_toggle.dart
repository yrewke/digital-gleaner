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
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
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
          padding: EdgeInsetsDirectional.zero,
          overlayColor: colors.ink,
          shape: const RoundedRectangleBorder(),
        ),
        child: Container(
          width: GTokens.toggleWidth,
          height: GTokens.toggleHeight,
          padding: const EdgeInsetsDirectional.all(GTokens.space2),
          decoration: BoxDecoration(
            color: value ? colors.a3 : null,
            border: Border.all(
              color: onChanged == null ? colors.a2 : colors.ink,
              width: GTokens.space2,
            ),
          ),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(reducedMotion),
            tween: Tween(end: value ? 1.0 : 0.0),
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 120),
            child: SizedBox.square(
              dimension: GTokens.toggleKnob,
              child: ColoredBox(
                color: onChanged == null ? colors.a2 : colors.ink,
              ),
            ),
            builder: (context, position, knob) {
              final ticks = position * 3;
              final step = (value ? ticks.floor() : ticks.ceil()) / 3;
              return Stack(
                children: [
                  PositionedDirectional(
                    start: GTokens.toggleTravel * step,
                    top: 0,
                    child: knob!,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
