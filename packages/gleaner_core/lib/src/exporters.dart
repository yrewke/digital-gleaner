import 'dart:convert';

import 'models.dart';
import 'pack.dart';

/// Exports packs as JSON, Markdown, or CSV.
class GleanerPackExporter implements PackExporter {
  /// Creates a stateless exporter for reuse across packs.
  const GleanerPackExporter();

  /// Exports the pack as JSON text.
  @override
  String toJson(Pack pack) => const JsonEncoder.withIndent('  ').convert({
    '_note_for_ai': noteForAi,
    'format': packFormat,
    'version': packVersion,
    'created': _utc(pack.created),
    'generator': {'app': 'Digital Gleaner', 'app_version': pack.appVersion},
    'videos': pack.reaps.map(_videoJson).toList(),
  });

  /// Exports the pack as UTF-8 CSV bytes.
  @override
  List<int> toCsv(Pack pack) {
    final csv = StringBuffer('\uFEFF');
    void row(Iterable<Object?> fields) {
      csv.write(fields.map(_csvField).join(','));
      csv.write('\r\n');
    }

    void writeComment(Comment comment, String parentId, CsvRowType type) {
      row(_commentRow(type, comment, parentId));
      for (final reply in comment.replies) {
        writeComment(reply, comment.id, CsvRowType.reply);
      }
    }

    row(csvColumns);
    for (final reap in pack.reaps) {
      final video = reap.video;
      final id = video.id;
      row([
        CsvRowType.video.csv,
        id,
        null,
        null,
        '0.000',
        _csvTime(video.duration),
        video.channel,
        video.title,
        video.likeCount,
        _utc(video.uploadDate),
      ]);
      row([
        CsvRowType.description.csv,
        '$id:description',
        id,
        null,
        null,
        null,
        null,
        reap.description,
        null,
        null,
      ]);

      if ((reap.request.advanced['chapters'] ?? true) == true) {
        for (final (index, chapter) in reap.chapters.indexed) {
          row([
            CsvRowType.chapter.csv,
            '$id:chapter:${index + 1}',
            id,
            null,
            _csvTime(chapter.start),
            _csvTime(chapter.end),
            null,
            chapter.title,
            null,
            null,
          ]);
        }
      }
      for (final transcript in reap.transcripts) {
        final cues = transcript.cues.indexed.toList()
          ..sort((a, b) {
            final byStart = a.$2.start.compareTo(b.$2.start);
            return byStart == 0 ? a.$1.compareTo(b.$1) : byStart;
          });
        for (final (index, (_, cue)) in cues.indexed) {
          row([
            CsvRowType.transcript.csv,
            '$id:${transcript.lang}:${index + 1}',
            id,
            transcript.lang,
            _csvTime(cue.start),
            _csvTime(cue.end),
            null,
            cue.text,
            null,
            null,
          ]);
        }
      }
      for (final comment in reap.comments) {
        writeComment(comment, id, CsvRowType.comment);
      }
      if (reap.request.advanced['live_chat'] == true) {
        for (final (index, message) in reap.liveChat.indexed) {
          row([
            CsvRowType.liveChat.csv,
            '$id:chat:${index + 1}',
            id,
            null,
            _csvTime(message.offset),
            null,
            message.author,
            message.text,
            null,
            _utc(message.timestamp),
          ]);
        }
      }
    }
    return utf8.encode(csv.toString());
  }

  /// Exports the pack as Markdown text.
  @override
  String toMarkdown(Pack pack) =>
      pack.reaps.map(_videoMarkdown).join('\n\n---\n\n');

  /// Returns a safe file name for the selected export format.
  @override
  String fileName(Pack pack, ExportFormat format) {
    final extension = switch (format) {
      ExportFormat.json => 'json',
      ExportFormat.markdown => 'md',
      ExportFormat.csv => 'csv',
    };
    if (pack.reaps.length != 1) {
      final stamp = pack.created.toUtc();
      return 'gleaner-pack-${_day(stamp)}-${_clock(stamp).replaceAll(':', '')}.$extension';
    }

    final video = pack.reaps.single.video;
    final title = _safeName(video.title).trim();
    final id = _truncate(_safeName(video.id), 120 - extension.length - 5);
    final suffix = ' [$id].$extension';
    return '${_truncate(title, 120 - suffix.length).trimRight()}$suffix';
  }
}

Map<String, Object?> _videoJson(Reap reap) {
  final video = reap.video;
  final settings = reap.request;
  return {
    'id': video.id,
    'url': video.url,
    'platform': video.platform,
    'title': video.title,
    'channel': video.channel,
    'channel_id': video.channelId,
    'duration': _seconds(video.duration),
    'views': video.viewCount,
    'likes': video.likeCount,
    'comment_count': video.commentCount,
    'upload_date': _utc(video.uploadDate),
    'thumbnail_url': video.thumbnailUrl,
    'reaped_at': _utc(reap.reapedAt),
    'yt_dlp': reap.producedBy == null ? reap.engineVersion : null,
    'produced_by': _producer(reap),
    'options': {
      'comment_preset': settings.preset.name,
      'comments_top': settings.limits.top,
      'replies_per_comment': settings.limits.repliesPer,
      'transcript_langs': settings.transcriptLangs,
      'advanced': settings.advanced,
    },
    'description': reap.description,
    'chapters': [
      for (final chapter in reap.chapters)
        {
          'start': _seconds(chapter.start),
          'end': _seconds(chapter.end),
          'title': chapter.title,
        },
    ],
    'transcripts': [
      for (final transcript in reap.transcripts)
        {
          'lang': transcript.lang,
          'kind': transcript.kind.name,
          'name': transcript.name,
          'cues': [
            for (final cue in transcript.cues)
              {
                'start': _seconds(cue.start),
                'end': _seconds(cue.end),
                'text': cue.text,
              },
          ],
        },
    ],
    'comments': reap.comments.map(_commentJson).toList(),
    'live_chat': [
      for (final message in reap.liveChat)
        {
          'offset': _seconds(message.offset),
          'author': message.author,
          'text': message.text,
          'timestamp': _utc(message.timestamp),
        },
    ],
    'sponsor_segments': [
      for (final segment in reap.sponsorSegments)
        {
          'start': _seconds(segment.start),
          'end': _seconds(segment.end),
          'category': segment.category,
        },
    ],
    'warnings': [
      for (final warning in reap.warnings)
        {'code': warning.code.name, 'detail': warning.detail},
    ],
  };
}

Map<String, Object?> _commentJson(Comment comment) => {
  'id': comment.id,
  'author': comment.author,
  'author_id': comment.authorId,
  'text': comment.text,
  'likes': comment.likes,
  'timestamp': _utc(comment.timestamp),
  'pinned': comment.isPinned,
  'by_uploader': comment.isByUploader,
  'replies': comment.replies.map(_commentJson).toList(),
};

List<Object?> _commentRow(CsvRowType type, Comment comment, String parentId) =>
    [
      type.csv,
      comment.id,
      parentId,
      null,
      null,
      null,
      comment.author,
      comment.text,
      comment.likes,
      _utc(comment.timestamp),
    ];

String _csvField(Object? value) =>
    '"${(value?.toString() ?? '').replaceAll('"', '""')}"';

double? _seconds(Duration? duration) =>
    duration == null ? null : duration.inMilliseconds / 1000;

String? _csvTime(Duration? duration) => _seconds(duration)?.toStringAsFixed(3);

String? _utc(DateTime? time) => time?.toUtc().toIso8601String();

String _producer(Reap reap) =>
    reap.producedBy ?? 'yt-dlp ${reap.engineVersion}';

String _videoMarkdown(Reap reap) {
  final video = reap.video;
  final date = reap.reapedAt.toUtc();
  final output = StringBuffer('# ${_inline(video.title)}\n\n');
  if (video.channel case final channel?) {
    output.writeln('- Channel: ${_inline(channel)}');
  }
  output.writeln('- Link: ${_inline(video.url)}');
  final metadata = [
    if (video.uploadDate case final published?) 'Published: ${_day(published)}',
    if (video.duration case final duration?) 'Duration: ${_elapsed(duration)}',
    if (video.viewCount case final views?) 'Views: ${_grouped(views)}',
  ];
  if (metadata.isNotEmpty) output.writeln('- ${metadata.join(' · ')}');
  output.writeln(
    '- Reaped: ${_day(date)} ${_clock(date)} UTC with ${_inline(_producer(reap))}',
  );
  if (reap.description case final description?
      when description.trim().isNotEmpty) {
    output.write('\n## Description\n${_plainMarkdown(description)}\n');
  }
  if (reap.chapters.isNotEmpty) {
    output.write('\n## Chapters\n');
    for (final chapter in reap.chapters) {
      output.writeln('- ${_elapsed(chapter.start)} ${_inline(chapter.title)}');
    }
  }
  for (final transcript in reap.transcripts) {
    if (transcript.cues.isEmpty) continue;
    output.write('\n## Transcript (${_inline(transcript.lang)})\n');
    for (final cue in transcript.cues) {
      output.writeln('[${_elapsed(cue.start)}] ${_plainMarkdown(cue.text)}');
    }
  }
  if (reap.comments.isNotEmpty) {
    final reaped = _commentCount(reap.comments);
    final total = reap.video.commentCount;
    final ofTotal = total != null && total > reaped
        ? ' of ${_grouped(total)}'
        : '';
    output.write('\n## Comments (${_grouped(reaped)}$ofTotal)\n');
    for (final comment in reap.comments) {
      _writeComment(output, comment, '');
    }
  }
  return output.toString().trimRight();
}

int _commentCount(List<Comment> comments) => comments.fold(
  comments.length,
  (count, comment) => count + _commentCount(comment.replies),
);

void _writeComment(StringBuffer output, Comment comment, String indent) {
  final metadata = [
    if (comment.author case final author?) '**${_inline(author)}**',
    if (comment.likes case final likes?)
      '${_grouped(likes)} ${likes == 1 ? 'like' : 'likes'}',
    if (comment.timestamp case final time?) _day(time),
  ];
  output.writeln('$indent- ${metadata.join(' · ')}');
  for (final line in _plainMarkdown(comment.text).split('\n')) {
    output.writeln('$indent  $line');
  }
  for (final reply in comment.replies) {
    _writeComment(output, reply, '$indent  ');
  }
}

String _inline(String text) => _plainMarkdown(text).replaceAll('\n', ' ');

String _plainMarkdown(String text) => const LineSplitter()
    .convert(text)
    .map((line) {
      final escaped = line.trimLeft().replaceAllMapped(
        RegExp(r'[\\\x60*_{}\[\]<>#|~&]'),
        (match) => '\\${match[0]}',
      );
      return escaped.replaceFirstMapped(
        RegExp(r'^(?:[-+=](?=\s|[-+=]|$)|\d{1,9}[.)](?=\s|$))'),
        (match) {
          final prefix = match[0]!;
          return '${prefix.substring(0, prefix.length - 1)}\\${prefix[prefix.length - 1]}';
        },
      );
    })
    .join('\n');

String _elapsed(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = _twoDigits(duration.inSeconds.remainder(60));
  return hours == 0
      ? '$minutes:$seconds'
      : '$hours:${_twoDigits(minutes)}:$seconds';
}

String _twoDigits(int n) => n.toString().padLeft(2, '0');

String _day(DateTime date) => date.toUtc().toIso8601String().split('T').first;

String _clock(DateTime utc) =>
    '${_twoDigits(utc.hour)}:${_twoDigits(utc.minute)}';

String _grouped(int number) => number.toString().replaceAllMapped(
  RegExp(r'\d(?=(?:\d{3})+$)'),
  (match) => '${match[0]},',
);

String _safeName(String text) =>
    text.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F\x7F]'), '_');

String _truncate(String text, int length) {
  if (text.length <= length) return text;
  final last = text.codeUnitAt(length - 1);
  return text.substring(
    0,
    last >= 0xD800 && last <= 0xDBFF ? length - 1 : length,
  );
}
