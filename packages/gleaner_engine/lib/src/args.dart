// The only place that builds yt-dlp arguments. Pure functions.

import 'package:gleaner_core/gleaner_core.dart';

import 'registry.dart';

/// Settings every call shares.
final class ArgsConfig {
  const ArgsConfig({required this.cacheDir, this.jsRuntime, this.denoPath, this.ffmpegLocation});

  /// yt-dlp cache (solved player JS). Speeds up YouTube calls.
  final String cacheDir;

  /// `--js-runtimes` value, e.g. `quickjs:C:\...\qjs.exe`, read on every
  /// call (the runtime can appear after an update). Null or a null result
  /// means none: Android's library adds its own QuickJS.
  final String? Function()? jsRuntime;
  final String? denoPath;

  /// Android: youtubedl-android always adds `--ffmpeg-location` to a
  /// libffmpeg.so we do not ship, and yt-dlp warns on every call. Our args
  /// come after the library's, so an existing folder without ffmpeg here
  /// wins and silences it. Gleaner never needs ffmpeg (text only).
  final String? ffmpegLocation;

  List<String> get base => forText(noJs: false);

  List<String> forText({required bool noJs}) {
    final js = noJs ? null : jsRuntime?.call();
    return [
      '--ignore-config',
      '--no-progress',
      '--no-color',
      '--cache-dir',
      cacheDir,
      // Clears both yt-dlp's default Deno and Android's prepended QuickJS.
      if (noJs) ...['--no-js-runtimes', '--ignore-no-formats-error'],
      if (!noJs && denoPath != null) ...['--js-runtimes', 'deno:$denoPath'],
      if (js != null) ...['--js-runtimes', js],
      if (ffmpegLocation != null) ...['--ffmpeg-location', ffmpegLocation!],
    ];
  }
}

/// Output template inside a per-call temp folder: info lands at
/// `<dir>/r.info.json`, a subtitle track at `<dir>/r.<key>.<ext>`.
String outputTemplate(String dir) => '$dir/r.%(ext)s';
String infoJsonPath(String dir) => '$dir/r.info.json';

List<String> versionArgs() => const ['--version'];

/// YouTube text calls first try without the JS player: `player_skip=js`
/// skips the JS challenge, so no runtime runs. Title, description,
/// chapters, captions and comments still arrive; only media formats are
/// lost, and Gleaner never downloads media. Measured 2026-12-04 (Light reap,
/// 3 videos x 2 runs, median): no JS 21 s, deno 30 s, node 33 s, QuickJS 64 s.
/// The engine retries with JS when the no-JS result fails or looks short.
///
/// Every YouTube extractor arg goes in one `--extractor-args` value: a
/// second `youtube:` value replaces the first (checked on 2026.11.23).
List<String> youtubeArgs(List<String> parts, {required bool noJs}) {
  final all = [if (noJs) 'player_skip=js', ...parts];
  return all.isEmpty ? const [] : ['--extractor-args', 'youtube:${all.join(';')}'];
}

/// Probe and the first page of a collection: one flat JSON on stdout.
List<String> probeArgs(ArgsConfig c, String url, {int limit = 50, bool noJs = false}) => [
      ...c.forText(noJs: noJs),
      ...youtubeArgs(const [], noJs: noJs),
      '-J',
      '--flat-playlist',
      '--skip-download',
      '--playlist-end',
      '${limit + 1}', // one extra entry tells us hasMore
      url,
    ];

List<String> listArgs(ArgsConfig c, ListRequest r) => [
      ...c.base,
      '-J',
      '--flat-playlist',
      '--skip-download',
      if (r.limit != null) ...['--playlist-end', '${r.limit! + 1}'],
      tabUrl(r.url, r.tab),
    ];

final _channelPath = RegExp(r'^(https?://(?:www\.|m\.)?youtube\.com/(?:@[^/?#]+|channel/[^/?#]+|c/[^/?#]+|user/[^/?#]+))(?:/[^?#]*)?');

/// YouTube channel URLs get the tab suffix; any other URL is left as is.
String tabUrl(String url, CollectionTab tab) {
  final m = _channelPath.firstMatch(url);
  if (m == null) return url;
  final suffix = switch (tab) {
    CollectionTab.videos => 'videos',
    CollectionTab.shorts => 'shorts',
    CollectionTab.live => 'streams',
  };
  return '${m.group(1)}/$suffix';
}

/// yt-dlp `max_comments`: total, parents, replies, replies per thread.
String maxComments(CommentLimits l) =>
    'all,${l.top ?? 'all'},all,${l.repliesPer ?? 'all'}';

/// Reap run 1: extraction. Writes `r.info.json` (with comments when asked).
/// Subtitles are left to run 2, which knows the exact track keys.
List<String> extractArgs(ArgsConfig c, ReapRequest r, String dir, List<OptionEntry> registry, {bool noJs = false}) {
  final limits = r.settings.limits;
  return [
    ...c.forText(noJs: noJs),
    '--skip-download',
    '--no-playlist',
    '--write-info-json',
    '--no-write-playlist-metafiles',
    if (!limits.isNone) '--write-comments',
    ...youtubeArgs([if (!limits.isNone) ...['max_comments=${maxComments(limits)}', 'comment_sort=top']], noJs: noJs),
    ...optionArgs(registry, r.settings.advanced),
    '-o',
    outputTemplate(dir),
    r.url,
  ];
}

/// Reap run 2: download exactly [trackKeys] from the saved info JSON, with no
/// second extraction.
List<String> subtitleArgs(ArgsConfig c, String dir, List<String> trackKeys, {bool noJs = false}) => [
      ...c.forText(noJs: noJs),
      ...youtubeArgs(const [], noJs: noJs),
      '--load-info-json',
      infoJsonPath(dir),
      '--skip-download',
      '--write-subs',
      '--write-auto-subs',
      '--sub-langs',
      trackKeys.map((k) => '^${_escape(k)}\$').join(','),
      '--sub-format',
      'vtt/best',
      '-o',
      outputTemplate(dir),
    ];

/// --sub-langs takes regexes; track keys are literal.
String _escape(String s) => s.replaceAllMapped(RegExp(r'[.*+?^${}()|\[\]\\]'), (m) => '\\${m[0]}');
