import 'dart:convert';

import 'package:gleaner_core/gleaner_core.dart';
import 'package:test/test.dart';

const _exporter = GleanerPackExporter();

Pack _pack({
  String title = 'Video title',
  List<Transcript> transcripts = const [],
  List<Comment> comments = const [],
}) {
  final created = DateTime.utc(2026, 12, 3);
  return Pack(
    created: created,
    appVersion: 'test-app',
    reaps: [
      Reap(
        video: VideoSummary(
          id: 'v',
          url: 'https://example.com/v',
          platform: 'example',
          title: title,
        ),
        reapedAt: created,
        engineVersion: 'test-version',
        request: const ReapSettings(),
        transcripts: transcripts,
        comments: comments,
      ),
    ],
  );
}

Map<String, dynamic> _decodePack(Pack pack) =>
    jsonDecode(utf8.decode(utf8.encode(_exporter.toJson(pack))))
        as Map<String, dynamic>;

Map<String, dynamic> _video(Map<String, dynamic> json) =>
    (json['videos'] as List).single as Map<String, dynamic>;

List<Object?> _commentShape(List<dynamic> comments) => [
  for (final comment in comments.cast<Map<String, dynamic>>())
    [comment['id'], _commentShape(comment['replies'] as List)],
];

Comment _thread(int index) {
  final id = 'c$index';
  return Comment(
    id: id,
    text: 'Top $index',
    author: 'Reader',
    replies: [
      Comment(
        id: '$id-b',
        parentId: id,
        text: 'First reply $index',
        author: 'Reader',
        replies: [
          Comment(
            id: '$id-b-1',
            parentId: '$id-b',
            text: 'Nested reply $index',
            author: 'Reader',
          ),
        ],
      ),
      Comment(
        id: '$id-a',
        parentId: id,
        text: 'Second reply $index',
        author: 'Reader',
      ),
    ],
  );
}

void main() {
  group('5,000 top-level comments with three levels', () {
    const threadCount = 5000;
    final pack = _pack(comments: List.generate(threadCount, _thread));

    test('JSON keeps the full tree in input order', () {
      final comments = _video(_decodePack(pack))['comments'] as List;
      final actual = _commentShape(comments);
      expect(actual, hasLength(threadCount));
      for (var i = 0; i < threadCount; i++) {
        expect(actual[i], [
          'c$i',
          [
            [
              'c$i-b',
              [
                ['c$i-b-1', []],
              ],
            ],
            ['c$i-a', []],
          ],
        ]);
      }
    });

    test('Markdown counts all comments and indents each reply level', () {
      final markdown = _exporter.toMarkdown(pack);
      final sections = markdown.split('\n## Comments ');
      expect(sections.length, 2);
      final lines = sections.last.split('\n');
      expect(lines.first, '(20,000)');
      expect(lines.length, 1 + threadCount * 8);
      for (var i = 0; i < threadCount; i++) {
        final offset = 1 + 8 * i;
        expect(
          lines.sublist(offset, offset + 8).join('\n'),
          '- **Reader**\n  Top $i\n'
          '  - **Reader**\n    First reply $i\n'
          '    - **Reader**\n      Nested reply $i\n'
          '  - **Reader**\n    Second reply $i',
        );
      }
    });

    test('CSV emits one row per comment in order with its immediate parent', () {
      // These fixtures have no embedded CRLF. The quoting test covers those.
      final rows = utf8.decode(_exporter.toCsv(pack)).split('\r\n');
      expect(rows.length, 3 + threadCount * 4 + 1);
      for (var i = 0; i < threadCount; i++) {
        final offset = 3 + 4 * i;
        expect(rows.sublist(offset, offset + 4), [
          '"comment","c$i","v","","","","Reader","Top $i","",""',
          '"reply","c$i-b","c$i","","","","Reader","First reply $i","",""',
          '"reply","c$i-b-1","c$i-b","","","","Reader","Nested reply $i","",""',
          '"reply","c$i-a","c$i","","","","Reader","Second reply $i","",""',
        ]);
      }
      expect(rows.last, isEmpty);
    });
  });

  for (final hasTrack in [true, false]) {
    final track = hasTrack ? 'an empty track' : 'no transcript tracks';
    test('exports $track and other absent content', () {
      final pack = _pack(
        transcripts: [
          if (hasTrack)
            const Transcript(lang: 'ar', kind: TranscriptKind.manual, cues: []),
        ],
      );
      final video = _video(_decodePack(pack));
      expect(video, containsPair('description', null));
      expect(video['comments'], isEmpty);
      expect(video['chapters'], isEmpty);
      expect(video['transcripts'], [
        if (hasTrack)
          {'lang': 'ar', 'kind': 'manual', 'name': null, 'cues': []},
      ]);

      final markdown = _exporter.toMarkdown(pack);
      expect(markdown, startsWith('# Video title\n'));
      expect(markdown, isNot(contains('\n## ')));

      final rows = utf8.decode(_exporter.toCsv(pack)).split('\r\n');
      expect(rows.skip(1), [
        '"video","v","","","0.000","","","Video title","",""',
        '"description","v:description","v","","","","","","",""',
        '',
      ]);
    });
  }

  test('RTL comments preserve UTF-8 bytes in JSON, Markdown, and CSV', () {
    const arabic = 'نص عربي';
    const mixed = '\u200Fالعربية English 🌾\u200E \u061Cتعليق\u200F';
    final pack = _pack(
      title: mixed,
      comments: const [
        Comment(id: 'c', text: arabic, author: 'Reader'),
        Comment(id: 'r', text: mixed, author: 'Reader'),
      ],
    );

    final json = _decodePack(pack);
    expect(json.keys.first, '_note_for_ai');
    expect(json['_note_for_ai'], noteForAi);
    final video = _video(json);
    final comments = (video['comments'] as List).cast<Map<String, dynamic>>();
    expect(utf8.encode(video['title'] as String), utf8.encode(mixed));
    expect(utf8.encode(comments[0]['text'] as String), utf8.encode(arabic));
    expect(utf8.encode(comments[1]['text'] as String), utf8.encode(mixed));

    final markdown = _exporter.toMarkdown(pack);
    expect(utf8.encode(markdown.split('\n').first), utf8.encode('# $mixed'));
    expect(
      utf8.encode(markdown.split('\n## Comments (2)\n').last),
      utf8.encode('- **Reader**\n  $arabic\n- **Reader**\n  $mixed'),
    );

    _expectTrailingCsvRows(_exporter.toCsv(pack), [
      '"video","v","","","0.000","","","$mixed","",""',
      '"description","v:description","v","","","","","","",""',
      '"comment","c","v","","","","Reader","$arabic","",""',
      '"comment","r","v","","","","Reader","$mixed","",""',
    ]);
  });

  test('CSV preserves quoted punctuation, line endings, and prefixes', () {
    const values = [
      'comma, "quote"\nLF\r\nCRLF',
      '=1',
      '+1',
      '-1',
      '@A1',
      '\uFEFFtext',
      '\ttext',
    ];
    final pack = _pack(
      comments: [
        for (final (i, value) in values.indexed)
          Comment(id: 'c$i', text: value),
      ],
    );
    final csv = _exporter.toCsv(pack);
    expect(csv.take(3), [0xEF, 0xBB, 0xBF]);
    _expectTrailingCsvRows(csv, [
      '"comment","c0","v","","","","","comma, ""quote""\nLF\r\nCRLF","",""',
      '"comment","c1","v","","","","","=1","",""',
      '"comment","c2","v","","","","","+1","",""',
      '"comment","c3","v","","","","","-1","",""',
      '"comment","c4","v","","","","","@A1","",""',
      '"comment","c5","v","","","","","\uFEFFtext","",""',
      '"comment","c6","v","","","","","\ttext","",""',
    ]);
  });

  test('Markdown escapes title and comment syntax within their blocks', () {
    const text = '# *em* _em_ `code` | [link](https://example.com)';
    const escaped =
        r'\# \*em\* \_em\_ \`code\` \| \[link\](https://example.com)';
    final markdown = _exporter.toMarkdown(
      _pack(
        title: text,
        comments: const [
          Comment(id: 'c', text: '$text\n$text', author: 'Reader'),
        ],
      ),
    );
    expect(markdown, startsWith('# $escaped\n\n'));
    expect(
      markdown,
      endsWith('\n## Comments (1)\n- **Reader**\n  $escaped\n  $escaped'),
    );
  });
}

void _expectTrailingCsvRows(List<int> csv, List<String> rows) {
  final bytes = utf8.encode('${rows.join('\r\n')}\r\n');
  expect(csv.skip(csv.length - bytes.length), bytes);
}
