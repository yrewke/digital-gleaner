import 'dart:io';

import 'package:gleaner_core/gleaner_core.dart';
import 'package:test/test.dart';

void main() {
  test('parses plain cues, identifiers, hours, settings and escaped text', () {
    final cues = parseVtt(
      '''
WEBVTT - subtitles
Kind: captions

NOTE skip this block
This is a note.

STYLE
::cue { color: white; }

00:01.050 --> 00:03.500
Plain cue

second
01:02:03.004 --> 01:02:05.000 align:start position:0%
<b>Hello</b><01:02:03.450><c.yellow> &amp; &#x1F44B;</c> &lt;tag&gt; &quot;hi&quot;

00:08.000 --> 00:09.000
<c> </c>
'''
          .replaceAll('\n', '\r\n'),
    );
    expect(cues.map((cue) => cue.text), ['Plain cue', 'Hello & 👋 <tag> "hi"']);
    expect(cues.first.start, const Duration(milliseconds: 1050));
    expect(cues.first.end, const Duration(milliseconds: 3500));
    expect(
      cues.last.start,
      const Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 4),
    );
    expect(cues.last.end, const Duration(hours: 1, minutes: 2, seconds: 5));
  });

  test('keeps new lines and drops six-cue rolling duplicates', () {
    final cues = parseVtt('''
WEBVTT

00:01.000 --> 00:02.000
First line

00:02.000 --> 00:03.000
First line

00:03.000 --> 00:04.000
First line
Second line

00:04.000 --> 00:05.000
Second line

00:05.000 --> 00:06.000
Second line
Third line
Fourth line

00:06.000 --> 00:07.000
Fourth line
''');

    expect(cues.map((cue) => cue.text), [
      'First line',
      'Second line',
      'Third line\nFourth line',
    ]);
    expect(cues.map((cue) => cue.start.inSeconds), [1, 3, 5]);
  });

  test('parses the engine fixture without repeated adjacent cue text', () {
    final fixture = File('test/fixtures/auto_en_orig.vtt').readAsStringSync();
    final cues = parseVtt(fixture);
    expect(cues, hasLength(5));
    expect(cues.first.text, "This is a three. It's sloppily written");
    for (var i = 1; i < cues.length; i++) {
      expect(cues[i].text, isNot(cues[i - 1].text), reason: 'Cue $i');
    }
  });
}
