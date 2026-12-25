/// The desktop engine without Flutter, for command line programs. The app uses
/// `gleaner_engine.dart`; both build the same engine.
library;

export 'package:gleaner_core/gleaner_core.dart' show GleanerEngine, OptionEntry;

export 'src/create_desktop.dart' show createDesktopEngine;
export 'src/desktop.dart' show ProcessGuard;
export 'src/engine.dart' show YtDlpEngine;
export 'src/quick.dart' show isTikTok, isTikTokVideo, isYouTube, searchUrl;
export 'src/updater.dart' show deleteIfUnused;
