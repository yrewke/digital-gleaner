import 'dart:async';
import 'dart:convert';

import 'models.dart';
import 'persistence.dart';
import 'store.dart';

/// Available application themes.
enum ThemeChoice { dark, light }

/// Available application font modes.
enum FontMode { mixed, plain, pixel }

/// Application preferences and default reap settings.
final class GleanerSettings {
  /// Combines app preferences with a copy of the default reap options.
  GleanerSettings({
    ReapSettings defaultReap = const ReapSettings(),
    this.theme = ThemeChoice.dark,
    this.fontMode = FontMode.mixed,
    this.locale = 'ar',
    this.saveFolder,
    this.sponsorBlockAllowed = false,
  }) : defaultReap = freezeReapSettings(defaultReap);

  /// Decodes saved settings from a JSON-compatible map.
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

  /// Whether transcript settings request only the original language.
  bool get originalLanguageOnly {
    final languages = defaultReap.transcriptLangs;
    return languages.length == 1 &&
        languages.single == ReapSettings.originalOnlyTranscriptLangs.single;
  }

  /// Returns a copy with the supplied settings replaced.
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

  /// Encodes this value as a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'defaultReap': reapSettingsToJson(defaultReap),
    'theme': theme.name,
    'fontMode': fontMode.name,
    'locale': locale,
    'saveFolder': saveFolder,
    'sponsorBlockAllowed': sponsorBlockAllowed,
  };
}

/// Loads and persists application settings.
final class SettingsController {
  /// Uses the supplied store to load and save preferences.
  SettingsController(this._store);

  static const _key = 'settings.v1';
  final KeyValueStore _store;
  final _operations = StoreOperations();
  final _changes = StreamController<GleanerSettings>.broadcast();
  GleanerSettings _current = GleanerSettings();

  /// The current in-memory preferences.
  GleanerSettings get current => _current;
  /// Emits settings after a load or update.
  Stream<GleanerSettings> get changes => _changes.stream;

  /// Loads saved preferences or restores defaults if none exist.
  Future<void> load() => _operations.run(() async {
    final saved = await _store.read(_key);
    _current = saved == null
        ? GleanerSettings()
        : GleanerSettings.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    _changes.add(_current);
  });

  /// Persists settings and emits the new state.
  Future<void> update(GleanerSettings settings) => _operations.run(() async {
    await _store.write(_key, jsonEncode(settings));
    _current = settings;
    _changes.add(_current);
  });
}
