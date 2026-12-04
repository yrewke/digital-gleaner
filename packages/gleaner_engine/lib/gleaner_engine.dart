/// Digital Gleaner engine: the only package that talks to yt-dlp.
///
/// The interface `GleanerEngine` lives in gleaner_core so pure Dart code
/// (queue, UI, tests) can use it without this plugin. This package holds the
/// adapters (Android, desktop), the option registry and the updater.
/// `app/` calls [createEngine]; nothing else should import adapter classes.
library;

export 'package:gleaner_core/gleaner_core.dart' show GleanerEngine, OptionEntry;

export 'src/create.dart' show createEngine;
export 'src/engine.dart' show YtDlpEngine;
export 'src/registry.dart' show optionRegistry;
export 'src/unavailable.dart' show UnavailableEngine;
