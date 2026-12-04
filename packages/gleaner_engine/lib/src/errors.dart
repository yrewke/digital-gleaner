// yt-dlp failure text -> GleanerError. The only place that reads yt-dlp
// error wording. Order matters: the first matching rule wins.

import 'package:gleaner_core/gleaner_core.dart';

final _rules = <(RegExp, ErrorCode)>[
  (RegExp(r'HTTP Error 429|Too Many Requests|rate.?limit|confirm you.re not a bot', caseSensitive: false), ErrorCode.rateLimited),
  (RegExp(r'Unsupported URL|is not a valid URL|No video formats found.*generic', caseSensitive: false), ErrorCode.unsupportedLink),
  (RegExp(r'confirm your age|age.restricted|inappropriate for some users|members.only|Join this channel|requires? (?:authentication|login)|--cookies', caseSensitive: false), ErrorCode.needsSignIn),
  (RegExp(r'Video unavailable|Private video|has been removed|no longer available|not available in your country|geo.?restrict|Premieres in|live event will begin|HTTP Error 404|does not exist', caseSensitive: false), ErrorCode.unavailable),
  (RegExp(r'getaddrinfo|Name or service not known|timed out|Network is unreachable|Connection (?:refused|reset|aborted)|urlopen error|Unable to download (?:webpage|API page)|\bSSL\b', caseSensitive: false), ErrorCode.network),
  (RegExp(r'Traceback \(most recent call last\)|ModuleNotFoundError|SyntaxError|ImportError|No such file or directory|not recognized as an internal', caseSensitive: false), ErrorCode.engineBroken),
];

final _platform = RegExp(r'ERROR: \[([A-Za-z]+)');
final _retryAfter = RegExp(r'[Rr]etry.after[^0-9]{0,5}(\d+)');

/// Maps a failed run. [stderr] is kept whole in `detail` for diagnostics.
GleanerError mapFailure(int exitCode, String stderr) {
  final errorLines = stderr.split('\n').where((l) => l.startsWith('ERROR')).join('\n');
  final text = errorLines.isEmpty ? stderr : errorLines;
  var code = ErrorCode.unknown;
  for (final (re, c) in _rules) {
    if (re.hasMatch(text)) {
      code = c;
      break;
    }
  }
  if (code == ErrorCode.unknown && exitCode == 127) code = ErrorCode.engineBroken;
  final p = _platform.firstMatch(text)?.group(1)?.toLowerCase();
  final retry = int.tryParse(_retryAfter.firstMatch(stderr)?.group(1) ?? '');
  return GleanerError(
    code,
    platform: p == null ? null : (p.startsWith('youtube') ? 'youtube' : p),
    retryAfter: code == ErrorCode.rateLimited && retry != null ? Duration(seconds: retry) : null,
    detail: stderr.trim().isEmpty ? 'exit code $exitCode' : stderr.trim(),
  );
}
