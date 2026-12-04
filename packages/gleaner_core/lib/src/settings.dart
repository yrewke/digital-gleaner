import 'dart:async';
import 'dart:convert';

import 'models.dart';
import 'persistence.dart';
import 'store.dart';

enum ThemeChoice { dark, light }

enum FontMode { mixed, plain, pixel }

final class GleanerSettings {
  GleanerSettings({
    ReapSettings defaultReap = const ReapSettings(),
    this.theme = ThemeChoice.dark,
    this.fontMode = FontMode.mixed,
    this.locale = 'ar',
    this.saveFolder,
    this.sponsorBlockAllowed = false,
  }) : defaultReap = freezeReapSettings(defaultReap);

  factory GleanerSettings.fromJson(Map<String, dynamic> json) =>
      GleanerSettings(
        defaultReap: reapSettingsFromJson(
          json['defaultReap'] as Map<String, dynamic>,
        ),
        theme: ThemeChoice.values.byName(json['theme'] as String),
        fontMode: FontMode.values.byName(json['fontMode'] as String),
        locale: json['locale'] as String,
        saveFolder: json['saveFolder'] as String?,
        sponsorBlockAllowed: json['sponsorBlockAllowed'] as bool,
      );

  static const _unchanged = Object();

  final ReapSettings defaultReap;
  final ThemeChoice theme;
  final FontMode fontMode;
  final String locale;
  final String? saveFolder;
  final bool sponsorBlockAllowed;

  bool get originalLanguageOnly {
    final languages = defaultReap.transcriptLangs;
    return languages.length == 1 &&
        languages.single == ReapSettings.originalOnlyTranscriptLangs.single;
  }

  GleanerSettings copyWith({
    ReapSettings? defaultReap,
    ThemeChoice? theme,
    FontMode? fontMode,
    String? locale,
    Object? saveFolder = _unchanged,
    bool? sponsorBlockAllowed,
    bool? originalLanguageOnly,
  }) {
    final reap = defaultReap ?? this.defaultReap;
    return GleanerSettings(
      defaultReap: switch (originalLanguageOnly) {
        null => reap,
        true => freezeReapSettings(
          reap,
          transcriptLangs: ReapSettings.originalOnlyTranscriptLangs,
        ),
        false => freezeReapSettings(
          reap,
          transcriptLangs: ReapSettings.defaultTranscriptLangs,
        ),
      },
      theme: theme ?? this.theme,
      fontMode: fontMode ?? this.fontMode,
      locale: locale ?? this.locale,
      saveFolder: identical(saveFolder, _unchanged)
          ? this.saveFolder
          : saveFolder as String?,
      sponsorBlockAllowed: sponsorBlockAllowed ?? this.sponsorBlockAllowed,
    );
  }

  Map<String, Object?> toJson() => {
    'defaultReap': reapSettingsToJson(defaultReap),
    'theme': theme.name,
    'fontMode': fontMode.name,
    'locale': locale,
    'saveFolder': saveFolder,
    'sponsorBlockAllowed': sponsorBlockAllowed,
  };
}

final class SettingsController {
  SettingsController(this._store);

  static const _key = 'settings.v1';
  final KeyValueStore _store;
  final _operations = StoreOperations();
  final _changes = StreamController<GleanerSettings>.broadcast();
  GleanerSettings _current = GleanerSettings();

  GleanerSettings get current => _current;
  Stream<GleanerSettings> get changes => _changes.stream;

  Future<void> load() => _operations.run(() async {
    final saved = await _store.read(_key);
    _current = saved == null
        ? GleanerSettings()
        : GleanerSettings.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    _changes.add(_current);
  });

  Future<void> update(GleanerSettings settings) => _operations.run(() async {
    await _store.write(_key, jsonEncode(settings));
    _current = settings;
    _changes.add(_current);
  });
}
