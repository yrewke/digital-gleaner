// yt-dlp failure text -> GleanerError. The only place that reads yt-dlp
// error wording. Order matters: the first matching rule wins.

import 'package:gleaner_core/gleaner_core.dart';

final _rules = <(RegExp, ErrorCode)>[
  // YouTube's "try again later" and captcha screens are rate limits too.
  (RegExp(r'HTTP Error 429|Too Many Requests|rate.?limit|confirm you.re not a bot|captcha|try again later', caseSensitive: false), ErrorCode.rateLimited),
  (RegExp(r'Unsupported URL|is not a valid URL|No video formats found.*generic', caseSensitive: false), ErrorCode.unsupportedLink),
  // Strong sign-in reasons first: members-only can arrive as "Video unavailable. ...members...".
  (RegExp(r'confirm your age|age.restricted|inappropriate for some users|members.only|channel.s members|Join this channel|Log in for access', caseSensitive: false), ErrorCode.needsSignIn),
  // Before the weak sign-in rule: "Private video. Sign in if you've been granted access ... --cookies".
  (RegExp(r'Private video|Video (?:is )?unavailable|has been removed|removed by the uploader|no longer available|available in your country|not available from your location|geo.?restrict|Premieres in|live event will begin|HTTP Error 404|does not exist', caseSensitive: false), ErrorCode.unavailable),
  (RegExp(r'requires? (?:authentication|login)|login required|--cookies|\bsign in\b', caseSensitive: false), ErrorCode.needsSignIn),
  (RegExp(r'getaddrinfo|Name or service not known|Temporary failure in name resolution|Failed to resolve|No route to host|timed out|Network is unreachable|Connection (?:refused|reset|aborted)|urlopen error|Unable to download (?:webpage|API page)|\bSSL\b', caseSensitive: false), ErrorCode.network),
  (RegExp(r'Traceback \(most recent call last\)|ModuleNotFoundError|SyntaxError|ImportError|No such file or directory|not recognized as an internal', caseSensitive: false), ErrorCode.engineBroken),
];

final _platform = RegExp(r'ERROR: \[([A-Za-z]+)');
final _retryAfter = RegExp(r'retry.after[^0-9]{0,5}(\d+)', caseSensitive: false);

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
  final seconds = int.tryParse(_retryAfter.firstMatch(stderr)?.group(1) ?? '');
  // YouTube session limit: yt-dlp says "rate-limited by YouTube for up to an hour".
  final retry = seconds != null ? Duration(seconds: seconds) : (text.contains('up to an hour') ? const Duration(hours: 1) : null);
  return GleanerError(
    code,
    platform: p == null ? null : (p.startsWith('youtube') ? 'youtube' : p),
    retryAfter: code == ErrorCode.rateLimited ? retry : null,
    detail: stderr.trim().isEmpty ? 'exit code $exitCode' : stderr.trim(),
  );
}
