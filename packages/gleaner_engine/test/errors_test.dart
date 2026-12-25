import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/errors.dart';

import 'helpers.dart';

ErrorCode code(String stderr, [int exit = 1]) => mapFailure(exit, stderr).code;

void main() {
  test('YouTube\'s second wording for a missing video', () {
    expect(mapFailure(1, 'ERROR: [youtube] aaaaaaaaaaa: This video is unavailable').code, ErrorCode.unavailable);
  });

  test('real yt-dlp error lines map to codes', () {
    expect(code("ERROR: Unable to download video subtitles for 'en-de': HTTP Error 429: Too Many Requests"), ErrorCode.rateLimited);
    expect(code("ERROR: [youtube] abc: Sign in to confirm you're not a bot. Use --cookies-from-browser"), ErrorCode.rateLimited);
    expect(code('ERROR: Unsupported URL: https://example.com/'), ErrorCode.unsupportedLink);
    expect(code('ERROR: [youtube] abc: Sign in to confirm your age. This video may be inappropriate for some users.'), ErrorCode.needsSignIn);
    expect(code('ERROR: [youtube] abc: Join this channel to get access to members-only content'), ErrorCode.needsSignIn);
    expect(code('ERROR: [youtube] abc: Video unavailable. This video is private'), ErrorCode.unavailable);
    expect(code('ERROR: [youtube] abc: Private video. Sign in if you have been granted access'), ErrorCode.unavailable);
    expect(code('ERROR: [youtube] abc: Premieres in 2 hours'), ErrorCode.unavailable);
    expect(code('ERROR: [youtube] abc: Unable to download webpage: <urlopen error [Errno 11001] getaddrinfo failed>'), ErrorCode.network);
    expect(code('Traceback (most recent call last):\n  File "yt_dlp/__main__.py"\nModuleNotFoundError: No module named x'), ErrorCode.engineBroken);
    expect(code('ERROR: something new and strange'), ErrorCode.unknown);
    expect(code('', 127), ErrorCode.engineBroken);
  });

  test('warnings before the ERROR line do not decide the code', () {
    const s = 'WARNING: [youtube] HTTP Error 429 on a side request, retrying\nERROR: [youtube] abc: Video unavailable';
    expect(code(s), ErrorCode.unavailable);
  });

  test('platform, retryAfter and detail', () {
    final e = mapFailure(1, 'ERROR: [TikTok] 123: HTTP Error 429: Too Many Requests (Retry-After: 120)');
    expect(e.platform, 'tiktok');
    expect(e.retryAfter, const Duration(seconds: 120));
    expect(e.detail, contains('429'));
    expect(mapFailure(1, 'ERROR: [youtube:tab] x: HTTP Error 404').platform, 'youtube');
    expect(mapFailure(3, '').detail, 'exit code 3');
  });

  group('fixture samples', () {
    final samples = (fixtureJson('stderr_samples.json')['samples'] as List).cast<Map<String, Object?>>();
    for (final s in samples) {
      test('${s['name']} (${s['source']})', () {
        final e = mapFailure(s['exit'] as int, s['stderr'] as String);
        expect(e.code.name, s['code']);
        expect(e.platform, s['platform']);
        final retry = s['retryAfterSeconds'] as int?;
        expect(e.retryAfter, retry == null ? isNull : Duration(seconds: retry));
        expect(e.detail, (s['stderr'] as String).trim());
      });
    }
  });
}
