// The second reader (python/gleaner_reader.py): its arguments and its output.
// Pure functions. It writes yt-dlp's fields, so parse.dart reads them; what
// yt-dlp has no field for is under `_gleaner`.

import 'package:gleaner_core/gleaner_core.dart';

import 'parse.dart';
import 'registry.dart';
import 'runner.dart';

/// Name of the reader in packs and diagnostics. Never shown in the UI.
const readerName = 'tiktok-reader';

/// Release file of a reader update.
const readerAsset = 'gleaner-reader.zip';

List<String> readerProbeArgs(String url) => ['probe', url];

List<String> readerReapArgs(ReapRequest r, String dir) {
  final limits = r.settings.limits;
  return [
    'reap',
    r.url,
    '--out',
    dir,
    '--top',
    '${limits.top ?? 'all'}',
    '--replies',
    '${limits.repliesPer ?? 'all'}',
    '--langs',
    r.settings.transcriptLangs.join(','),
  ];
}

/// One reap from the reader's info JSON. [vtt] reads the captions file of a
/// language.
({Reap reap, List<String> problems}) readerReap(
  Map<String, Object?> info,
  ReapSettings settings, {
  required DateTime reapedAt,
  required String Function(String lang) vtt,
  required List<OptionEntry> registry,
}) {
  final extra = (info['_gleaner'] as Map).cast<String, Object?>();
  final version = '${extra['reader']}';
  final limits = settings.limits;
  final comments = flatComments(info);
  final state = extra['comments'];
  return (
    reap: Reap(
      video: videoSummary(info),
      reapedAt: reapedAt,
      engineVersion: version,
      producedBy: '$readerName $version',
      request: settings,
      description: info['description'] is String ? info['description'] as String : null,
      transcripts: [
        for (final t in (extra['transcripts'] as List).cast<Map<Object?, Object?>>())
          Transcript(
            lang: t['lang'] as String,
            kind: TranscriptKind.values.byName(t['kind'] as String),
            cues: parseVtt(vtt(t['lang'] as String)),
          ),
      ],
      comments: limits.isNone ? const [] : buildCommentTree(comments, limits),
      extras: videoExtras(info),
      warnings: [
        for (final m in (extra['missing'] as List).cast<List<Object?>>())
          ReapWarning(WarningCode.values.byName(m[0] as String), m[1] as String),
        // These need a platform that has them (YouTube).
        if (optionValue(registry, settings.advanced, 'live_chat') == true) const ReapWarning(WarningCode.liveChatUnavailable),
        if (optionValue(registry, settings.advanced, 'sponsorblock') == true) const ReapWarning(WarningCode.sponsorBlockFailed),
        if (state is Map && state['complete'] != true)
          ReapWarning(WarningCode.partialComments, '${state['held']} of ${info['comment_count'] ?? 'unknown'}'),
      ],
    ),
    problems: [
      for (final e in extra['errors'] as List) '$e',
      if (state is Map && state['complete'] != true)
        'comments held after each pass: ${state['passes']}, platform counter: ${info['comment_count']}',
    ],
  );
}

/// Smoke test for a fresh reader version. Offline, so a blocked address does
/// not send a good version back. Null = pass.
Future<String?> readerSmokeTest(YtDlpRunner runner, String expectedVersion) async {
  try {
    final v = await runner.run(const ['--version']);
    final got = v.stdout.trim();
    if (got != expectedVersion) return 'version is "$got", expected "$expectedVersion"';
    final t = await runner.run(const ['--self-test']);
    return t.exitCode == 0 ? null : t.stderr.trim();
  } on Object catch (e) {
    return '$e';
  }
}
