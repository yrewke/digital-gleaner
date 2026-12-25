import 'dart:convert';

import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:test/test.dart';

const _exporter = GleanerPackExporter();

Pack _pack({
  String title = 'A "quote", and\na second line',
  ReapSettings settings = const ReapSettings(advanced: {'live_chat': true}),
  bool multi = false,
}) {
  final created = DateTime.utc(2026, 12, 3, 22, 10);
  final reap = Reap(
    video: VideoSummary(
      id: 'v',
      url: 'https://example.com/v',
      platform: 'example',
      title: title,
      duration: const Duration(milliseconds: 12345),
      viewCount: 6412,
    ),
    reapedAt: created,
    engineVersion: 'test-version',
    request: settings,
    description: '# Hidden heading\n[A link](https://example.org)',
    chapters: const [Chapter(Duration.zero, Duration(seconds: 2), 'Intro')],
    transcripts: const [
      Transcript(
        lang: 'ar',
        kind: TranscriptKind.automatic,
        cues: [
          Cue(Duration(seconds: 2), Duration(seconds: 3), 'Later'),
          Cue(Duration(milliseconds: 250), Duration(seconds: 1), 'Earlier'),
        ],
      ),
    ],
    comments: [
      Comment(
        id: 'c',
        text: 'Comment text',
        author: 'Reader',
        likes: 5,
        timestamp: created,
        replies: [
          Comment(
            id: 'r',
            parentId: 'c',
            text: 'Reply text',
            author: 'Reply author',
            likes: 1,
            timestamp: created,
          ),
        ],
      ),
    ],
    liveChat: const [ChatMessage(offset: Duration(seconds: 12), text: 'Chat')],
  );
  return Pack(
    created: created,
    appVersion: 'test-app',
    reaps: [reap, if (multi) reap],
  );
}

String _csv(Pack pack) => utf8.decode(_exporter.toCsv(pack).skip(3).toList());

void main() {
  test('JSON preserves key order, nulls, empty lists and seconds', () {
    final text = _exporter.toJson(
      _pack(
        settings: const ReapSettings(
          preset: CommentPreset.full,
          transcriptLangs: ['orig'],
        ),
      ),
    );
    expect(text, startsWith('{\n  "_note_for_ai":'));
    final json = jsonDecode(text) as Map<String, dynamic>;
    expect(json.keys, [
      '_note_for_ai',
      'format',
      'version',
      'created',
      'generator',
      'videos',
    ]);
    final video = (json['videos'] as List).single as Map<String, dynamic>;
    expect(video.keys, [
      'id',
      'url',
      'platform',
      'title',
      'channel',
      'channel_id',
      'duration',
      'views',
      'likes',
      'comment_count',
      'upload_date',
      'thumbnail_url',
      'reaped_at',
      'yt_dlp',
      'produced_by',
      'options',
      'description',
      'chapters',
      'transcripts',
      'comments',
      'live_chat',
      'sponsor_segments',
      'warnings',
    ]);
    expect(video['channel'], isNull);
    expect(video['upload_date'], isNull);
    expect(video['duration'], 12.345);
    expect(video['options'], {
      'comment_preset': 'full',
      'comments_top': null,
      'replies_per_comment': null,
      'transcript_langs': ['orig'],
      'advanced': <String, Object>{},
    });
    expect(video['sponsor_segments'], isEmpty);
    final transcript = (video['transcripts'] as List).single as Map;
    expect(transcript['name'], isNull);
    expect((transcript['cues'] as List).last, {
      'start': .25,
      'end': 1,
      'text': 'Earlier',
    });
    expect(DateTime.parse(json['created'] as String).isUtc, isTrue);
  });

  test(
    'sample pack keeps requested languages and contains Arabic and English',
    () {
      final reap = sampleReap();
      final json = jsonDecode(_exporter.toJson(samplePack())) as Map;
      final video = (json['videos'] as List).single as Map;
      expect((video['options'] as Map)['transcript_langs'], ['orig', 'en']);
      expect(reap.transcripts.map((transcript) => transcript.lang), [
        'ar',
        'en',
      ]);
      expect(reap.comments, hasLength(20));
    },
  );

  test('CSV emits BOM, quoted fields, exact header, CRLF and ordered rows', () {
    final pack = _pack();
    expect(_exporter.toCsv(pack).take(3), [0xEF, 0xBB, 0xBF]);
    final records = _csv(pack).split('\r\n');
    expect(records, hasLength(10));
    expect(
      records.first,
      '"type","id","parent_id","lang","start","end","author","text","likes","timestamp"',
    );
    expect(
      records[1],
      '"video","v","","","0.000","12.345","","A ""quote"", and\na second line","",""',
    );
    expect(records[2], startsWith('"description","v:description","v",'));
    expect(records[3], startsWith('"chapter","v:chapter:1","v",'));
    expect(
      records[4],
      '"transcript","v:ar:1","v","ar","0.250","1.000","","Earlier","",""',
    );
    expect(records[5], startsWith('"transcript","v:ar:2","v","ar","2.000"'));
    expect(records[6], startsWith('"comment","c","v",'));
    expect(records[7], startsWith('"reply","r","c",'));
    expect(records[8], startsWith('"live_chat","v:chat:1","v","","12.000",""'));
    expect(records.last, isEmpty);
  });

  test('CSV omits extra row types when their options are off', () {
    final csv = _csv(
      _pack(settings: const ReapSettings(advanced: {'chapters': false})),
    );
    expect(csv, isNot(contains('"chapter"')));
    expect(csv, isNot(contains('"live_chat"')));
  });

  test('Markdown escapes user markup and indents replies', () {
    final md = _exporter.toMarkdown(_pack(title: '# A title', multi: true));
    expect(md, startsWith(r'# \# A title'));
    expect(md, contains('## Description\n'));
    expect(md, contains(r'\# Hidden heading'));
    expect(md, contains(r'\[A link\](https://example.org)'));
    expect(md, contains('## Chapters\n- 0:00 Intro'));
    expect(md, contains('## Transcript (ar)'));
    expect(md, contains('## Comments (2)'));
    expect(
      md,
      contains(
        '- **Reader** · 5 likes · 2026-12-03\n  Comment text\n'
        '  - **Reply author** · 1 like · 2026-12-03\n    Reply text',
      ),
    );
    expect(md, contains('\n\n---\n\n# '));
    expect(md, contains('- Duration: 0:12 · Views: 6,412'));
  });

  test('file names replace invalid characters and retain ids when trimmed', () {
    expect(
      _exporter.fileName(_pack(title: 'Bad:/name?'), ExportFormat.json),
      'Bad__name_ [v].json',
    );
    final longTitle = List.filled(120, '🌾').join();
    final name = _exporter.fileName(
      _pack(title: longTitle),
      ExportFormat.markdown,
    );
    expect(name.length, lessThanOrEqualTo(120));
    expect(name, endsWith(' [v].md'));
    expect(utf8.decode(utf8.encode(name)), name);
    expect(
      _exporter.fileName(
        _pack(title: 'Bad?title', multi: true),
        ExportFormat.csv,
      ),
      'gleaner-pack-2026-12-03-2210.csv',
    );
  });
}
