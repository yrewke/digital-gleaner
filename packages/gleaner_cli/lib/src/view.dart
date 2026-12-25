// Engine results as compact JSON maps, for `--json` and for MCP replies.

import 'dart:convert';

import 'package:gleaner_core/gleaner_core.dart';

import 'gleaner.dart';

String compactJson(Object? v) => jsonEncode(v);

String cut(String? s, int? max) =>
    s == null ? '' : (max == null || s.length <= max ? s : '${_whole(s, max)}... [${s.length - max} more characters]');

/// The first [n] units of [s], never half of an emoji.
String _whole(String s, int n) => n > 0 && (s.codeUnitAt(n - 1) & 0xFC00) == 0xD800 ? s.substring(0, n - 1) : s.substring(0, n);

Map<String, Object?> _filled(Map<String, Object?> m) => {
      for (final MapEntry(:key, :value) in m.entries)
        if (value != null && value != '' && !(value is List && value.isEmpty)) key: value,
    };

String? _day(DateTime? t) => t?.toUtc().toIso8601String().split('T').first;

String grouped(int n) => '$n'.replaceAllMapped(RegExp(r'\d(?=(?:\d{3})+$)'), (m) => '${m[0]},');

String stamp(Duration d) {
  String two(int n) => '$n'.padLeft(2, '0');
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

Map<String, Object?> videoView(VideoSummary v) => _filled({
      'id': v.id,
      'title': v.title,
      'url': v.url,
      'channel': v.channel,
      'upload_date': _day(v.uploadDate),
      'duration': v.duration?.inSeconds,
      'views': v.viewCount,
      'likes': v.likeCount,
      'live_now': v.isLive ? true : null,
    });

Map<String, Object?> infoView(Reap r, {int? descChars}) {
  final v = r.video, x = r.extras;
  return _filled({
    ...videoView(v),
    'comment_count': v.commentCount,
    'channel_id': v.channelId,
    'channel_url': x.channelUrl,
    'channel_handle': x.handle,
    'channel_follower_count': x.followerCount,
    'reposts': x.repostCount,
    'saves': x.saveCount,
    'sound': x.sound,
    'captions': x.captionLangs,
    'auto_captions': x.autoCaptionLangs,
    'tags': x.tags,
    'chapters': [
      for (final c in r.chapters) {'start': stamp(c.start), 'title': c.title},
    ],
    'description': cut(r.description, descChars),
  });
}

Map<String, Object?> listView(CollectionPage p) => _filled({
      'title': p.title,
      'kind': p.kind.name,
      'channel_follower_count': p.followerCount,
      'more_available': p.hasMore ? true : null,
    });

Map<String, Object?> commentView(Comment c, {int? textChars}) => _filled({
      'author': c.author,
      'text': cut(c.text, textChars),
      'likes': c.likes,
      'date': _day(c.timestamp),
      'pinned': c.isPinned ? true : null,
      'by_uploader': c.isByUploader ? true : null,
      'replies': [for (final r in c.replies) commentView(r, textChars: textChars)],
    });

/// "X of Y" with the reason for the difference, so a short or empty list is
/// never read as "no more comments".
({int read, int? total, String text}) commentCount(Got<Reap> got) {
  final r = got.value;
  final read = r.comments.fold(r.comments.length, (n, c) => n + c.replies.length);
  final total = r.video.commentCount;
  final limits = r.request.limits;
  final count = '${grouped(read)} of ${total == null ? 'an unknown number' : grouped(total)}';
  final String why;
  if (limits.isNone) {
    why = 'comments were not read';
  } else if (r.warnings.any((w) => w.code == WarningCode.partialComments)) {
    why = 'more exist but the platform did not hand them over';
  } else if (r.warnings.any((w) => w.code == WarningCode.commentsDisabled)) {
    why = 'comments are turned off, or the platform did not give any';
  } else if (total != null && read >= total) {
    why = 'all';
  } else if (got.partial != null) {
    why = 'cut short by the time limit';
  } else if ((limits.top != null && r.comments.length >= limits.top!) ||
      (limits.repliesPer != null && r.comments.any((c) => c.replies.length >= limits.repliesPer!))) {
    why = 'the limits of this request; ask for more to get more';
  } else {
    why = 'everything the platform showed';
  }
  return (read: read, total: total, text: '$count ($why)');
}

/// One transcript line per cue: `[mm:ss] text`.
List<String> transcriptLines(Transcript t) => [for (final c in t.cues) '[${stamp(c.start)}] ${c.text.replaceAll('\n', ' ')}'];

List<String> warningTexts(Got<Reap> got) => [
      ?got.partial,
      for (final w in got.value.warnings) warningText(w),
    ];
