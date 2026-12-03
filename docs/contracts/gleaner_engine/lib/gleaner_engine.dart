/// Digital Gleaner engine: the only package that talks to yt-dlp.
/// The interface `GleanerEngine` lives in gleaner_core so pure Dart code
/// (queue, tests, UI) can use it without this plugin. This package holds the
/// adapters (Android, desktop), the option registry entries and the updater.
library;

export 'package:gleaner_core/gleaner_core.dart' show GleanerEngine, OptionEntry;
