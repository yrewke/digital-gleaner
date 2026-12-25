// yt-dlp output line -> comment progress. Only comments report counts;
// other stages are emitted by the engine at step boundaries.

import 'package:gleaner_core/gleaner_core.dart';

// yt-dlp's page line, or the reader's own line.
final _page = RegExp(r'(?:Downloading comment.*?\(|^\[gleaner\] comments )(\d+)/~?(\d+)');
final _extracted = RegExp(r'Extracted (\d+) comments');

/// Comment counts from a line, or null. [wanted] caps the total shown,
/// because yt-dlp reports the video's full comment count.
ReapProgress? commentProgress(String line, {int? wanted}) {
  final m = _page.firstMatch(line);
  if (m != null) {
    final total = int.parse(m[2]!);
    return ReapProgress(ReapStage.comments,
        done: int.parse(m[1]!), total: wanted == null || total < wanted ? total : wanted);
  }
  final e = _extracted.firstMatch(line);
  if (e != null) {
    final n = int.parse(e[1]!);
    return ReapProgress(ReapStage.comments, done: n, total: n);
  }
  return null;
}

/// The platform's full comment count from a page line (`~Y`), or null.
int? platformCommentTotal(String line) => int.tryParse(_page.firstMatch(line)?[2] ?? '');
