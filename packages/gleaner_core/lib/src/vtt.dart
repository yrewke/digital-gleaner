import 'models.dart';

const _timestamp = r'(?:\d{2,}:)?[0-5]\d:[0-5]\d\.\d{3}';
final _timing = RegExp(
  r'^\s*(' + _timestamp + r')\s+-->\s+(' + _timestamp + r')(?:\s|$)',
);
final _tag = RegExp(r'<[^>\n]*>');
final _entity = RegExp(r'&(#(?:[xX][0-9a-fA-F]+|\d+)|[A-Za-z]+);');
const _namedEntities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'nbsp': '\u00a0',
  'lrm': '\u200e',
  'rlm': '\u200f',
  'quot': '"',
  'apos': "'",
};

/// Parses WebVTT text into timed cues.
List<Cue> parseVtt(String text) {
  final cues = <Cue>[];
  String? previousLine;
  final blocks = text
      .replaceFirst(RegExp(r'^\uFEFF'), '')
      .replaceAll(RegExp(r'\r\n?'), '\n')
      .split(RegExp(r'\n{2,}'));
  for (final block in blocks) {
    final lines = block.split('\n');
    final first = lines.first.trim();
    if (first.isEmpty ||
        RegExp(r'^(?:WEBVTT|NOTE|STYLE|REGION)(?:\s|$)').hasMatch(first)) {
      continue;
    }
    // A cue identifier may occupy the first line.
    final timingIndex = _timing.hasMatch(first) ? 0 : 1;
    if (timingIndex >= lines.length) continue;
    final timing = _timing.firstMatch(lines[timingIndex]);
    if (timing == null) continue;

    final payload = lines
        .skip(timingIndex + 1)
        .map(_plainLine)
        .where((line) => line.isNotEmpty)
        .toList();
    if (payload.isEmpty) continue;
    final repeats = payload.first == previousLine;
    previousLine = payload.last;
    final cueText = payload.skip(repeats ? 1 : 0).join('\n');
    if (cueText.isEmpty || cueText == (cues.isEmpty ? null : cues.last.text)) {
      continue;
    }
    cues.add(Cue(_duration(timing[1]!), _duration(timing[2]!), cueText));
  }
  return cues;
}

String _plainLine(
  String line,
) => line.replaceAll(_tag, '').replaceAllMapped(_entity, (match) {
  final name = match[1]!;
  if (!name.startsWith('#')) return _namedEntities[name] ?? match[0]!;
  final hex = name.length > 2 && name[1].toLowerCase() == 'x';
  final code = int.tryParse(name.substring(hex ? 2 : 1), radix: hex ? 16 : 10);
  if (code == null || code > 0x10FFFF || (code >= 0xD800 && code <= 0xDFFF)) {
    return '\uFFFD';
  }
  return String.fromCharCode(code);
}).trim();

Duration _duration(String stamp) {
  final parts = stamp.split(RegExp(r'[:.]')).map(int.parse).toList();
  return Duration(
    hours: parts.length == 4 ? parts.first : 0,
    minutes: parts[parts.length - 3],
    seconds: parts[parts.length - 2],
    milliseconds: parts.last,
  );
}
