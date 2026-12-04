import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

void main() {
  const optionAliases = {
    'opt.chapters.label': 'chap',
    'opt.chapters.hint': 'chapS',
    'opt.translate_to.label': 'trl',
    'opt.live_chat.label': 'chat',
    'opt.live_chat.hint': 'chatS',
    'opt.sponsorblock.label': 'sb',
    'opt.sponsorblock.hint': 'sbS',
  };

  test('both languages have the same keys and all message types', () {
    expect(GStrings.ar.keys.toSet(), GStrings.en.keys.toSet());
    final keys = [
      ...optionAliases.keys,
      'opt.translate_to.hint',
      'queue.keepOpen',
      for (final code in ErrorCode.values) 'err.${code.name}',
      for (final code in WarningCode.values) 'warn.${code.name}',
    ];
    for (final dictionary in [GStrings.ar, GStrings.en]) {
      for (final key in keys) {
        expect(dictionary[key], isNotEmpty, reason: key);
      }
      for (final MapEntry(key: key, value: source) in optionAliases.entries) {
        expect(dictionary[key], dictionary[source], reason: key);
      }
    }
  });

  for (final language in ['ar', 'en']) {
    test('$language uses Western digits and falls back to a missing key', () {
      final strings = GStrings(Locale(language));
      expect(strings.t('missing.key'), 'missing.key');
      expect(strings.formatNumber(123.5), '123.5');
      expect(strings.formatDuration(const Duration(seconds: 65)), '1:05');
      expect(strings.formatDuration(const Duration(seconds: 3665)), '1:01:05');
      expect(
        strings.commentCount(1000, 6412),
        language == 'ar' ? '1,000 من 6,412' : '1,000 of 6,412',
      );
    });
  }
}
