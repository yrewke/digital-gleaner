import 'package:gleaner_core/gleaner_core.dart';
import 'package:test/test.dart';

void main() {
  test('finds the first URL within Arabic shared text', () {
    expect(
      extractUrl(
        'شاهد الفيديو (https://example.com/watch?v=abc). https://example.org',
      ),
      'https://example.com/watch?v=abc',
    );
  });

  test('keeps balanced parentheses in an uppercase-scheme URL', () {
    expect(
      extractUrl('HTTPS://example.com/A_(B)).'),
      'HTTPS://example.com/A_(B)',
    );
  });

  test('returns null when text contains no HTTP URL', () {
    expect(extractUrl('شاهد الفيديو'), isNull);
    expect(extractUrl('ftp://example.org'), isNull);
  });
}
