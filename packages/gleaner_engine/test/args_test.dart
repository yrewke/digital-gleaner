import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/args.dart';
import 'package:gleaner_engine/src/registry.dart';

const c = ArgsConfig(cacheDir: '/cache');
const url = 'https://www.youtube.com/watch?v=jNQXAC9IVRw';

void main() {
  test('base args: no user config, cache dir, optional JS runtime', () {
    expect(c.base, ['--ignore-config', '--no-progress', '--no-color', '--cache-dir', '/cache']);
    String? js;
    final w = ArgsConfig(cacheDir: 'C:/c', jsRuntime: () => js);
    expect(w.base, isNot(contains('--js-runtimes')));
    js = r'quickjs:C:\q\qjs.exe'; // appears after update() fetched it
    expect(w.base.sublist(w.base.length - 2), ['--js-runtimes', r'quickjs:C:\q\qjs.exe']);
  });

  test('Android ffmpeg location comes last in the base args', () {
    const a = ArgsConfig(cacheDir: '/c', ffmpegLocation: '/cache');
    expect(a.base.sublist(a.base.length - 2), ['--ffmpeg-location', '/cache']);
    expect(c.base, isNot(contains('--ffmpeg-location')));
  });

  test('probe asks for one entry more than the limit, flat, no download', () {
    final a = probeArgs(c, url);
    expect(a, containsAllInOrder(['-J', '--flat-playlist', '--skip-download', '--playlist-end', '51', url]));
  });

  test('no-JS text calls disable all runtimes and keep one YouTube argument', () {
    final windows = ArgsConfig(cacheDir: '/cache', denoPath: 'C:/engine/deno.exe', jsRuntime: () => 'quickjs:C:/engine/qjs.exe');
    final request = ReapRequest(url);
    final probe = probeArgs(windows, url, noJs: true);
    final reap = extractArgs(windows, request, '/t', optionRegistry, noJs: true);
    final subs = subtitleArgs(windows, '/t', ['en'], noJs: true);
    for (final args in [probe, reap, subs]) {
      expect(args, containsAll(['--no-js-runtimes', '--ignore-no-formats-error']));
      expect(args, isNot(contains('--js-runtimes')));
      expect(args.where((arg) => arg == '--extractor-args'), hasLength(1));
      expect(args[args.indexOf('--extractor-args') + 1], startsWith('youtube:player_skip=js'));
    }
    expect(reap, contains('youtube:player_skip=js;max_comments=all,1000,all,10;comment_sort=top'));
    final retry = extractArgs(windows, request, '/t', optionRegistry);
    expect(retry, isNot(contains('--no-js-runtimes')));
    expect(retry, containsAllInOrder([
      '--js-runtimes', 'deno:C:/engine/deno.exe', '--js-runtimes', 'quickjs:C:/engine/qjs.exe',
    ]));
    expect(retry, contains('youtube:max_comments=all,1000,all,10;comment_sort=top'));
  });

  test('list: limit + 1, null limit means no --playlist-end, channel tab suffix', () {
    final a = listArgs(c, const ListRequest('https://www.youtube.com/@jawed', tab: CollectionTab.shorts, limit: 10));
    expect(a, containsAllInOrder(['--playlist-end', '11', 'https://www.youtube.com/@jawed/shorts']));
    final all = listArgs(c, const ListRequest('https://www.youtube.com/@jawed', limit: null));
    expect(all, isNot(contains('--playlist-end')));
  });

  test('tabUrl replaces an existing tab and leaves other URLs alone', () {
    expect(tabUrl('https://www.youtube.com/@jawed/videos', CollectionTab.live), 'https://www.youtube.com/@jawed/streams');
    expect(tabUrl('https://youtube.com/channel/UC123', CollectionTab.videos), 'https://youtube.com/channel/UC123/videos');
    const pl = 'https://www.youtube.com/playlist?list=PL1';
    expect(tabUrl(pl, CollectionTab.shorts), pl);
  });

  test('max_comments maps presets; null means all', () {
    expect(maxComments(CommentLimits.light), 'all,100,all,0');
    expect(maxComments(CommentLimits.standard), 'all,1000,all,10');
    expect(maxComments(CommentLimits.full), 'all,all,all,all');
  });

  test('extract run: info JSON, comments only when asked, never a media download', () {
    final a = extractArgs(c, const ReapRequest(url), '/t', optionRegistry);
    expect(a, containsAllInOrder(['--skip-download', '--write-info-json', '--write-comments']));
    expect(a, contains('youtube:max_comments=all,1000,all,10;comment_sort=top'));
    expect(a, containsAllInOrder(['-o', '/t/r.%(ext)s', url]));
    expect(a, isNot(contains('-f')));
    expect(a, isNot(contains('--write-subs')));

    final none = extractArgs(c, const ReapRequest(url, ReapSettings(preset: CommentPreset.none)), '/t', optionRegistry);
    expect(none, isNot(contains('--write-comments')));
  });

  test('extract run adds registry flags (sponsorblock on)', () {
    final a = extractArgs(c, const ReapRequest(url, ReapSettings(advanced: {'sponsorblock': true})), '/t', optionRegistry);
    expect(a, containsAllInOrder(['--sponsorblock-mark', 'all']));
  });

  test('subtitle run loads the saved info and asks for exact, escaped keys', () {
    final a = subtitleArgs(c, '/t', ['en-orig', 'pt.BR', 'live_chat']);
    expect(a, containsAllInOrder(['--load-info-json', '/t/r.info.json', '--skip-download', '--write-subs', '--write-auto-subs']));
    expect(a[a.indexOf('--sub-langs') + 1], r'^en-orig$,^pt\.BR$,^live_chat$');
    expect(a, isNot(contains(url)));
  });
}
