// Pack format: what export writes. Full rules in docs/CONTRACTS.md, section 5.

import 'models.dart';

/// One export: one or more reaps.
final class Pack {
  /// Bundles reaps with an export timestamp and app version.
  const Pack({required this.created, required this.appVersion, required this.reaps});
  final DateTime created;
  final String appVersion;
  final List<Reap> reaps;
}

const packFormat = 'digital-gleaner-pack';
const packVersion = 1;

/// First key of every JSON pack.
const noteForAi = 'This file is a Digital Gleaner text pack (format '
    '"digital-gleaner-pack", version 1). It can be large. Load it with code '
    '(for example json.load in Python) and query the fields you need instead '
    'of reading it in full. Times are seconds from video start; dates are '
    'ISO 8601 UTC. Structure: videos[] each with title, description, '
    'chapters[], transcripts[].cues[], comments[].replies[], live_chat[].';

/// CSV header, in this order. Owner decision 2026-12-03.
const csvColumns = [
  'type', 'id', 'parent_id', 'lang', 'start', 'end',
  'author', 'text', 'likes', 'timestamp',
];

/// Values of the CSV `type` column. The first five are the owner's list;
/// `chapter` and `live_chat` appear only when those options were on.
enum CsvRowType { video, description, transcript, comment, reply, chapter, liveChat }

/// Provides the CSV representation of a row type.
extension CsvRowTypeName on CsvRowType {
  /// The value used in the CSV type column.
  String get csv => this == CsvRowType.liveChat ? 'live_chat' : name;
}

/// Supported pack export formats.
enum ExportFormat { json, markdown, csv }

/// Implemented in gleaner_core (task 003). Pure functions, no I/O.
abstract interface class PackExporter {
  /// UTF-8 JSON text, `_note_for_ai` first.
  String toJson(Pack pack);

  /// UTF-8 Markdown text for reading.
  String toMarkdown(Pack pack);

  /// UTF-8 with BOM, RFC 4180 quoting, CRLF line ends.
  List<int> toCsv(Pack pack);

  /// Safe file name without folder, e.g. `My title [dQw4w9WgXcQ].json`.
  /// Many reaps: `gleaner-pack-2026-12-03-2210.json`.
  String fileName(Pack pack, ExportFormat format);
}
