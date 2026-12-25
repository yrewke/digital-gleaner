// Contract tests (manager, T-1). They pin the public contract in
// docs/CONTRACTS.md. A failure here means the contract changed: update
// CONTRACTS.md and get the manager's review, do not just edit the test.

import 'dart:convert';

import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:test/test.dart';

void main() {
  group('comment presets (GLEANER.md owner decision)', () {
    test('limits per preset', () {
      expect(CommentPreset.none.limits!.top, 0);
      expect(CommentPreset.light.limits!.top, 100);
      expect(CommentPreset.light.limits!.repliesPer, 0);
      expect(CommentPreset.standard.limits!.top, 1000);
      expect(CommentPreset.standard.limits!.repliesPer, 10);
      expect(CommentPreset.full.limits!.top, isNull);
      expect(CommentPreset.full.limits!.repliesPer, isNull);
      expect(CommentPreset.custom.limits, isNull);
    });

    test('ReapSettings defaults and custom limits', () {
      const s = ReapSettings();
      expect(s.preset, CommentPreset.standard);
      expect(s.transcriptLangs, ['orig', 'en']);
      expect(ReapSettings.originalOnlyTranscriptLangs, ['orig']);
      expect(s.advanced, isEmpty);
      const c = ReapSettings(
        preset: CommentPreset.custom,
        customLimits: CommentLimits(top: 5),
      );
      expect(c.limits.top, 5);
      expect(c.limits.repliesPer, isNull);
    });
  });

  group('option registry', () {
    final options = FakeGleanerEngine().options;

    test('V1 ids are present and stable', () {
      expect(
        options.map((o) => o.id),
        containsAll(['chapters', 'translate_to', 'live_chat', 'sponsorblock']),
      );
    });

    test('ids are unique', () {
      final ids = options.map((o) => o.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('defaults are accepted by their own spec', () {
      for (final o in options) {
        expect(o.accepts(o.defaultValue), isTrue, reason: o.id);
      }
    });

    test('third-party options default to off', () {
      for (final o in options.where((o) => o.sendsDataTo != null)) {
        expect(o.defaultValue, anyOf(false, ''), reason: o.id);
      }
      final sb = options.firstWhere((o) => o.id == 'sponsorblock');
      expect(sb.sendsDataTo, isNotNull);
    });

    test('accepts checks type and range', () {
      const n = OptionSpec(
        id: 'n',
        type: OptionType.number,
        section: OptionSection.text,
        labelKey: 'k',
        defaultValue: 1,
        min: 0,
        max: 3,
      );
      expect(n.accepts(2), isTrue);
      expect(n.accepts(4), isFalse);
      expect(n.accepts('2'), isFalse);
    });
  });

  group('pack format', () {
    final exporter = GleanerPackExporter();
    final pack = samplePack();

    test('JSON: _note_for_ai first, then format and version', () {
      final map = jsonDecode(exporter.toJson(pack)) as Map<String, dynamic>;
      expect(map.keys.take(3), ['_note_for_ai', 'format', 'version']);
      expect(map['_note_for_ai'], noteForAi);
      expect(map['format'], packFormat);
      expect(map['version'], packVersion);
      expect(map['videos'], isA<List>());
    });

    test('JSON: keys are never dropped, times are seconds', () {
      final map = jsonDecode(exporter.toJson(pack)) as Map<String, dynamic>;
      final v = (map['videos'] as List).first as Map<String, dynamic>;
      for (final k in [
        'id', 'url', 'platform', 'title', 'channel', 'channel_id', 'duration',
        'views', 'likes', 'comment_count', 'upload_date', 'thumbnail_url', 'reaped_at', 'yt_dlp', 'produced_by',
        'options', 'description', 'chapters', 'transcripts', 'comments',
        'live_chat', 'sponsor_segments', 'warnings',
      ]) {
        expect(v.containsKey(k), isTrue, reason: k);
      }
      final cue = ((v['transcripts'] as List).first as Map)['cues'][0] as Map;
      expect(cue['start'], isA<num>());
    });

    test('CSV: BOM, exact header, CRLF', () {
      final bytes = exporter.toCsv(pack);
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      final text = utf8.decode(bytes.skip(3).toList());
      final header = text.split('\r\n').first;
      expect(header, csvColumns.map((c) => '"$c"').join(','));
      expect(csvColumns, [
        'type', 'id', 'parent_id', 'lang', 'start', 'end',
        'author', 'text', 'likes', 'timestamp',
      ]);
    });

    test('CSV: main row types present', () {
      final text = utf8.decode(exporter.toCsv(pack).skip(3).toList());
      expect(text, contains('"video"'));
      expect(text, contains('"transcript"'));
      expect(text, contains('"comment"'));
      expect(text, contains('"reply"'));
    });

    test('Markdown starts with the video title heading', () {
      final md = exporter.toMarkdown(pack);
      expect(md.trimLeft(), startsWith('# '));
      expect(md, contains('## Transcript'));
    });

    test('file names', () {
      final one = Pack(
        created: DateTime.utc(2026, 12, 3, 22, 10),
        appVersion: '1.0.0',
        reaps: [sampleReap()],
      );
      final name = exporter.fileName(one, ExportFormat.json);
      expect(name, endsWith('[${sampleReap().video.id}].json'));
      expect(name, isNot(matches(RegExp(r'[<>:"/\\|?*]'))));
      final many = Pack(
        created: DateTime.utc(2026, 12, 3, 22, 10),
        appVersion: '1.0.0',
        reaps: [sampleReap(), sampleReap()],
      );
      expect(exporter.fileName(many, ExportFormat.csv), 'gleaner-pack-2026-12-03-2210.csv');
      expect(exporter.fileName(many, ExportFormat.markdown), endsWith('.md'));
    });
  });

  group('engine contract via FakeGleanerEngine', () {
    test('reap emits progress then exactly one ReapDone last', () async {
      final engine = FakeGleanerEngine(step: Duration.zero);
      final events = await engine.reap(const ReapRequest('https://example.com/v')).toList();
      expect(events.last, isA<ReapDone>());
      expect(events.whereType<ReapDone>().length, 1);
      expect(events.first, isA<ReapProgress>());
    });

    test('errors are GleanerError', () {
      expect(const GleanerError(ErrorCode.rateLimited), isA<Exception>());
      expect(
        const GleanerError(ErrorCode.unknown, detail: 'x').toString(),
        contains('unknown'),
      );
    });

    test('update ends with UpdateFinished', () async {
      final events = await FakeGleanerEngine(step: Duration.zero).update().toList();
      expect(events.last, isA<UpdateFinished>());
    });
  });
}
