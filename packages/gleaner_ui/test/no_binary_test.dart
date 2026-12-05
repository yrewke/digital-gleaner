import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

final _binary = RegExp(r'^[01]{4,}$');
final _token = RegExp(r'''//|/\*|r?(?:"""|\x27{3}|"|\x27)|[{}]''');
final _escape = RegExp(
  r'\\(?:x([\da-fA-F]{2})|u([\da-fA-F]{4})|u\{([\da-fA-F]+)\}|(.))',
);

void main() {
  test('UI strings contain no standalone binary runs', () {
    for (final strings in [GStrings.en, GStrings.ar, GStrings.languageNames]) {
      for (final MapEntry(:key, :value) in strings.entries) {
        expect(_binary.hasMatch(value), isFalse, reason: key);
      }
    }

    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      final scanner = _LiteralScanner(source, (value, offset) {
        final line = '\n'.allMatches(source.substring(0, offset)).length + 1;
        expect(_binary.hasMatch(value), isFalse, reason: '$file, line $line');
      });
      scanner.scanCode();
    }
  });
}

class _LiteralScanner {
  _LiteralScanner(this.source, this.onLiteral);

  final String source;
  final void Function(String, int) onLiteral;
  int _offset = 0;

  void scanCode({bool interpolation = false}) {
    var braces = 0;
    while (_offset < source.length) {
      final token = _token.allMatches(source, _offset).firstOrNull;
      if (token == null) return;
      _offset = token.end;
      switch (token[0]!) {
        case '//':
          final newline = source.indexOf('\n', _offset);
          _offset = newline < 0 ? source.length : newline + 1;
        case '/*':
          _skipComment();
        case '{':
          braces++;
        case '}':
          if (braces == 0 && interpolation) return;
          braces--;
        case final opening:
          _scanString(opening, token.start);
      }
    }
  }

  void _skipComment() {
    var depth = 1;
    while (_offset < source.length && depth > 0) {
      if (source.startsWith('/*', _offset)) {
        depth++;
        _offset += 2;
      } else if (source.startsWith('*/', _offset)) {
        depth--;
        _offset += 2;
      } else {
        _offset++;
      }
    }
  }

  void _scanString(String opening, int start) {
    final raw = opening.startsWith('r');
    final quote = raw ? opening.substring(1) : opening;
    final contentStart = _offset;
    while (_offset < source.length) {
      if (source.startsWith(quote, _offset)) {
        final content = source.substring(contentStart, _offset);
        _offset += quote.length;
        onLiteral(
          raw
              ? content
              : content.replaceAllMapped(_escape, (match) {
                  final hex = match[1] ?? match[2] ?? match[3];
                  return hex == null
                      ? match[4]!
                      : String.fromCharCode(int.parse(hex, radix: 16));
                }),
          start,
        );
        return;
      }
      if (!raw && source.startsWith(r'\', _offset)) {
        _offset += 2;
      } else if (!raw && source.startsWith('\u0024{', _offset)) {
        _offset += 2;
        scanCode(interpolation: true);
      } else {
        _offset++;
      }
    }
  }
}
