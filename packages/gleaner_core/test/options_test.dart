import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:test/test.dart';

void main() {
  test('accepts only values of the specified type and range', () {
    const cases = [
      (OptionType.toggle, true, [true, false], [0, 'true']),
      (OptionType.choice, 'en', ['en'], ['ar', 0]),
      (OptionType.language, '', ['', 'en-US'], [true, 1]),
      (OptionType.number, 2, [1, 2, 3], [0, 4, 2.0, '2']),
      (OptionType.text, '', ['', 'some text'], [false, 0]),
    ];
    for (final (type, defaultValue, accepted, rejected) in cases) {
      final spec = OptionSpec(
        id: type.name,
        type: type,
        section: OptionSection.text,
        labelKey: 'label',
        defaultValue: defaultValue,
        choices: const [OptionChoice('en', 'English')],
        min: 1,
        max: 3,
      );
      expect(
        accepted.map(spec.accepts),
        everyElement(isTrue),
        reason: type.name,
      );
      expect(
        rejected.map(spec.accepts),
        everyElement(isFalse),
        reason: type.name,
      );
    }
  });

  test('all third-party options default to false', () {
    final options = FakeGleanerEngine().options;
    expect(options, hasLength(4));
    expect(
      options
          .where((option) => option.sendsDataTo != null)
          .map((option) => option.defaultValue),
      [false],
    );
  });
}
