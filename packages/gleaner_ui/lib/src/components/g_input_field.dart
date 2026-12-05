import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    this.label,
    this.keyboardType,
    this.inputFormatters,
    this.enabled = true,
    this.error,
  });

  final String hint;
  final TextEditingController? controller;
  final String? leadingIcon;
  final Widget? trailing;
  final ValueChanged<String>? onSubmitted;
  final TextDirection textDirection;
  final String? label;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final colors = GTokens.of(context);
    return TextField(
      enabled: enabled,
      controller: controller,
      onSubmitted: onSubmitted,
      textDirection: textDirection,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        errorText: error,
        labelText: GTokens.westernDigits(label ?? hint),
        hintText: label == null ? null : GTokens.westernDigits(hint),
        hintTextDirection: Directionality.of(context),
        hintStyle: TextStyle(color: colors.a1),
        contentPadding: const EdgeInsetsDirectional.symmetric(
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
