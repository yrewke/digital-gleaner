final _url = RegExp(r'''https?://[^\s<>"“”«»]+''', caseSensitive: false);
final _trailingPunctuation = RegExp(r'''[.,!?;:'،؛؟…’]$''');

/// Extracts the first valid HTTP or HTTPS URL from shared text.
String? extractUrl(String sharedText) {
  for (final match in _url.allMatches(sharedText)) {
    final url = _stripPunctuation(match[0]!);
    final parsed = Uri.tryParse(url);
    if (parsed != null && parsed.host.isNotEmpty) return url;
  }
  return null;
}

String _stripPunctuation(String url) {
  const brackets = {')': '(', ']': '[', '}': '{'};
  while (url.isNotEmpty) {
    final last = url[url.length - 1];
    final opening = brackets[last];
    final unmatched =
        opening != null &&
        last.allMatches(url).length > opening.allMatches(url).length;
    if (!_trailingPunctuation.hasMatch(last) && !unmatched) break;
    url = url.substring(0, url.length - 1);
  }
  return url;
}
