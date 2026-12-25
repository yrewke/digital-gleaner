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

  test('no message names a tool inside the engine', () {
    for (final dictionary in [GStrings.ar, GStrings.en]) {
      for (final MapEntry(:key, :value) in dictionary.entries) {
        // Licence titles keep the real names.
        if (key == 'yt-dlp third-party licences') continue;
        expect(
          value.toLowerCase(),
          isNot(matches(RegExp('yt-?dlp|scraper|reader'))),
          reason: key,
        );
      }
    }
  });

  test('values are filled, placeholders match and digits are Western', () {
    final placeholder = RegExp(r'\{\w+\}');
    List<String> found(String value) =>
        placeholder.allMatches(value).map((match) => match[0]!).toList()
          ..sort();
    for (final key in GStrings.en.keys) {
      final ar = GStrings.ar[key]!, en = GStrings.en[key]!;
      // Empty on purpose: About hides the source line until a URL is set.
      if (key != 'about.sourceUrl') {
        expect(ar.trim(), isNotEmpty, reason: key);
        expect(en.trim(), isNotEmpty, reason: key);
      }
      expect(found(ar), found(en), reason: key);
      expect(
        ar,
        isNot(matches(RegExp('[\u0660-\u0669\u06F0-\u06F9]'))),
        reason: key,
      );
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
