import 'dart:convert';

import 'package:gleaner_core/gleaner_core.dart';
import 'package:test/test.dart';

void main() {
  test('settings defaults and original language toggle', () {
    final defaults = GleanerSettings();
    expect(defaults.defaultReap.preset, CommentPreset.standard);
    expect(defaults.defaultReap.transcriptLangs, ['orig', 'en']);
    expect(defaults.originalLanguageOnly, isFalse);
    expect(defaults.theme, ThemeChoice.dark);
    expect(defaults.fontMode, FontMode.mixed);
    expect(defaults.locale, 'ar');
    expect(defaults.saveFolder, isNull);
    expect(defaults.sponsorBlockAllowed, isFalse);

    final original = defaults.copyWith(originalLanguageOnly: true);
    expect(original.defaultReap.transcriptLangs, ['orig']);
    expect(original.originalLanguageOnly, isTrue);
    expect(
      original
          .copyWith(originalLanguageOnly: false)
          .defaultReap
          .transcriptLangs,
      ['orig', 'en'],
    );
    expect(
      defaults
          .copyWith(defaultReap: const ReapSettings(transcriptLangs: ['en']))
          .originalLanguageOnly,
      isFalse,
    );
  });

  test(
    'JSON preserves custom settings and allows clearing the save folder',
    () {
      final languages = ['orig', 'en-US'];
      final advanced = <String, Object>{
        'chapters': false,
        'translate_to': 'ar',
      };
      final settings = GleanerSettings(
        defaultReap: ReapSettings(
          preset: CommentPreset.custom,
          customLimits: const CommentLimits(repliesPer: 7),
          transcriptLangs: languages,
          advanced: advanced,
        ),
        theme: ThemeChoice.light,
        fontMode: FontMode.pixel,
        locale: 'en',
        saveFolder: 'exports',
        sponsorBlockAllowed: true,
      );
      languages.clear();
      advanced.clear();
      expect(settings.defaultReap.transcriptLangs, ['orig', 'en-US']);
      expect(settings.defaultReap.advanced, {
        'chapters': false,
        'translate_to': 'ar',
      });

      final restored = GleanerSettings.fromJson(
        jsonDecode(jsonEncode(settings)) as Map<String, dynamic>,
      );
      expect(restored.toJson(), settings.toJson());
      expect(restored.defaultReap.limits.top, isNull);
      expect(restored.defaultReap.limits.repliesPer, 7);
      expect(restored.copyWith(locale: 'ar').saveFolder, 'exports');
      expect(restored.copyWith(saveFolder: null).saveFolder, isNull);
    },
  );

  test('updates emit changes and survive a new controller', () async {
    final store = MemoryStore();
    final controller = SettingsController(store);
    final changes = controller.changes.take(2).toList();
    final updated = controller.current.copyWith(
      theme: ThemeChoice.light,
      originalLanguageOnly: true,
    );
    await controller.load();
    await controller.update(updated);
    expect(await changes, [isA<GleanerSettings>(), same(updated)]);
    expect(controller.current, same(updated));
    expect(await store.read('settings.v1'), isNotNull);

    final restored = SettingsController(store);
    await restored.load();
    expect(restored.current.toJson(), updated.toJson());
  });
}
