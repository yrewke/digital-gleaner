import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_engine/src/quick.dart';

void main() {
  const id = 'jNQXAC9IVRw';
  const watch = 'https://www.youtube.com/watch?v=$id';

  test('YouTube link shapes give one canonical summary', () {
    for (final url in [
      watch,
      'https://youtube.com/watch?v=$id&t=5s&list=PL1',
      'http://m.youtube.com/watch?feature=share&v=$id',
      'https://music.youtube.com/watch?v=$id',
      'https://youtu.be/$id?si=abc',
      'https://www.youtube.com/shorts/$id',
      'https://www.youtube.com/live/$id?feature=share',
      'https://www.youtube-nocookie.com/embed/$id',
      '  $watch  ',
    ]) {
      final s = quickSummary(url);
      expect(s, isNotNull, reason: url);
      expect((s!.id, s.url, s.platform, s.title), (id, watch, 'youtube', ''), reason: url);
      expect(s.thumbnailUrl, 'https://i.ytimg.com/vi/$id/hqdefault.jpg');
    }
  });

  test('TikTok video link', () {
    final s = quickSummary('https://www.tiktok.com/@scout2015/video/6718335390845095173?lang=en')!;
    expect((s.id, s.platform, s.title), ('6718335390845095173', 'tiktok', ''));
    expect(s.url, 'https://www.tiktok.com/@scout2015/video/6718335390845095173');
    expect(s.thumbnailUrl, isNull);
  });

  test('anything else is null: collections, bad ids, other sites, text', () {
    for (final url in [
      'https://www.youtube.com/@jawed',
      'https://www.youtube.com/playlist?list=PL1',
      'https://www.youtube.com/results?search_query=zoo',
      'https://www.youtube.com/watch?v=short',
      'https://youtu.be/',
      'https://www.tiktok.com/@scout2015',
      'https://vimeo.com/22439234',
      'https://evil.com/watch?v=$id',
      'https://youtube.com.evil.com/watch?v=$id',
      'ftp://youtube.com/watch?v=$id',
      'not a link',
      '',
    ]) {
      expect(quickSummary(url), isNull, reason: url);
    }
  });
}
