import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_engine/src/registry.dart';

void main() {
  test('V1 ids, unique, in order', () {
    expect(optionRegistry.map((e) => e.spec.id), ['chapters', 'translate_to', 'live_chat', 'sponsorblock']);
  });

  test('every default is accepted, and third-party options default off', () {
    for (final e in optionRegistry) {
      expect(e.spec.accepts(e.spec.defaultValue), isTrue, reason: e.spec.id);
      if (e.spec.sendsDataTo != null) expect(e.spec.defaultValue, isFalse, reason: e.spec.id);
      expect(e.spec.labelKey, 'opt.${e.spec.id}.label');
    }
  });

  test('default values produce no extra yt-dlp flags', () {
    expect(optionArgs(optionRegistry, const {}), isEmpty);
  });

  test('invalid and unknown values fall back to defaults', () {
    expect(optionValue(optionRegistry, const {'chapters': 'yes'}, 'chapters'), isTrue);
    expect(optionArgs(optionRegistry, const {'sponsorblock': 1, 'nope': true}), isEmpty);
    expect(optionArgs(optionRegistry, const {'sponsorblock': true}), ['--sponsorblock-mark', 'all']);
  });
}
