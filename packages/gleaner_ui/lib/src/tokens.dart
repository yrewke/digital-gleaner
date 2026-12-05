import 'package:flutter/material.dart';

class GTokens {
  const GTokens(Brightness brightness)
    : bg = brightness == Brightness.dark ? darkBackground : darkInk,
      ink = brightness == Brightness.dark ? darkInk : darkBackground;

  static GTokens of(BuildContext context) =>
      GTokens(Theme.of(context).brightness);

  static const darkBackground = Color(0xFF05070A);
  static const darkInk = Color(0xFFEEF1F4);

  final Color bg;
  final Color ink;

  Color get a1 => ink.withValues(alpha: .64);
  Color get a2 => ink.withValues(alpha: .34);
  Color get a3 => ink.withValues(alpha: .14);
  Color get a4 => ink.withValues(alpha: .07);

  static const radius4 = Radius.circular(4);
  static const radius8 = Radius.circular(8);
  static const radius12 = Radius.circular(12);
  static const radius24 = Radius.circular(24);
  static const pill = Radius.circular(999);

  static const space2 = 2.0;
  static const space3 = 3.0;
  static const space4 = 4.0;
  static const space6 = 6.0;
  static const space8 = 8.0;
  static const space10 = 10.0;
  static const space12 = 12.0;
  static const space14 = 14.0;
  static const space16 = 16.0;
  static const space20 = 20.0;

  static const buttonInset = 22.0;
  static const cursorHeight = 18.0;
  static const toggleWidth = 52.0;
  static const toggleHeight = 26.0;
  static const toggleKnob = 18.0;
  static const toggleTravel = 26.0;
  static const slotWidth = 24.0;
  static const badgeIconSize = 22.0;

  static const touchTarget = Size(44, 44);

  static String westernDigits(String text) => text.replaceAllMapped(
    RegExp(r'[\u0660-\u0669\u06F0-\u06F9]'),
    (match) => (match[0]!.codeUnitAt(0) & 0xF).toString(),
  );
}
