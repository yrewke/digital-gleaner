// The only place that builds yt-dlp arguments. Pure functions.

import 'package:gleaner_core/gleaner_core.dart';

import 'registry.dart';

/// Settings every call shares.
final class ArgsConfig {
  const ArgsConfig({required this.cacheDir, this.jsRuntime});

  /// yt-dlp cache (solved player JS). Speeds up YouTube calls.
  final String cacheDir;

  /// `--js-runtimes` value, e.g. `quickjs:C:\...\qjs.exe`, read on every
  /// call (the runtime can appear after an update). Null or a null result
  /// means none: Android's library adds its own QuickJS.
  final String? Function()? jsRuntime;

  List<String> get base {
    final js = jsRuntime?.call();
    return [
        '--ignore-config',
        '--no-progress',
        '--no-color',
        '--cache-dir',
        cacheDir,
        // Adds to yt-dlp's default (deno) on purpose: deno solves YouTube's
        // JS challenge in a few seconds, QuickJS takes 30-40 s per call
        // (measured 2026-12-04). QuickJS is the fallback when deno is absent.
        if (js != null) ...['--js-runtimes', js],
      ];
  }
}

/// Output template inside a per-call temp folder: info lands at
/// `<dir>/r.info.json`, a subtitle track at `<dir>/r.<key>.<ext>`.
String outputTemplate(String dir) => '$dir/r.%(ext)s';
String infoJsonPath(String dir) => '$dir/r.info.json';

List<String> versionArgs() => const ['--version'];

/// Probe and the first page of a collection: one flat JSON on stdout.
List<String> probeArgs(ArgsConfig c, String url, {int limit = 50}) => [
      ...c.base,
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
List<String> extractArgs(ArgsConfig c, ReapRequest r, String dir, List<OptionEntry> registry) {
  final limits = r.settings.limits;
  return [
    ...c.base,
    '--skip-download',
    '--no-playlist',
    '--write-info-json',
    '--no-write-playlist-metafiles',
    if (!limits.isNone) ...[
      '--write-comments',
      '--extractor-args',
      'youtube:max_comments=${maxComments(limits)};comment_sort=top',
    ],
    ...optionArgs(registry, r.settings.advanced),
    '-o',
    outputTemplate(dir),
    r.url,
  ];
}

/// Reap run 2: download exactly [trackKeys] from the saved info JSON, with no
/// second extraction.
List<String> subtitleArgs(ArgsConfig c, String dir, List<String> trackKeys) => [
      ...c.base,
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
