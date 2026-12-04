import 'package:flutter/material.dart';

import '../icon.dart';
import '../tokens.dart';

class GInputField extends StatelessWidget {
  const GInputField({
    super.key,
    required this.hint,
    this.controller,
    this.leadingIcon,
    this.trailing,
    this.onSubmitted,
    this.textDirection = TextDirection.ltr,
  });

  final String hint;
  final TextEditingController? controller;
  final String? leadingIcon;
  final Widget? trailing;
  final ValueChanged<String>? onSubmitted;
  final TextDirection textDirection;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    return TextField(
      controller: controller,
      onSubmitted: onSubmitted,
      textDirection: textDirection,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: GTokens.westernDigits(hint),
        hintTextDirection: Directionality.of(context),
        hintStyle: TextStyle(color: colors.a1),
        contentPadding: const EdgeInsets.symmetric(
          vertical: GTokens.space10,
          horizontal: GTokens.space12,
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: colors.a2),
          borderRadius: const BorderRadius.all(GTokens.radius12),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: colors.ink),
          borderRadius: const BorderRadius.all(GTokens.radius12),
        ),
        prefixIcon: leadingIcon == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: GTokens.space12,
                  end: GTokens.space8,
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: colors.a1),
                  child: GIcon(leadingIcon!, size: 16),
                ),
              ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: trailing,
        suffixIconConstraints: const BoxConstraints(),
      ),
    );
  }
}
