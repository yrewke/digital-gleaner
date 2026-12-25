import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/parse.dart';

import 'helpers.dart';

void main() {
  final info = fixtureJson('youtube_info.json');

  test('video summary from real YouTube info JSON', () {
    final v = videoSummary(info);
    expect(v.id, 'jNQXAC9IVRw');
    expect(v.platform, 'youtube');
    expect(v.title, 'Me at the zoo');
    expect(v.channel, 'jawed');
    expect(v.channelId, 'UC4QobU6STFB0P71PMvOGN5A');
    expect(v.duration, const Duration(seconds: 19));
    expect(v.uploadDate, DateTime.utc(2005, 4, 24));
    expect(v.url, 'https://www.youtube.com/watch?v=jNQXAC9IVRw');
    expect(v.thumbnailUrl, startsWith('https://i.ytimg.com/'));
    expect(v.isLive, isFalse);
    // With --write-comments yt-dlp stores the fetched count here.
    expect(v.commentCount, 100);
    expect(videoSummary(info, commentTotal: 10642675).commentCount, 10642675);
  });

  test('video summary from real TikTok info JSON', () {
    final v = videoSummary(fixtureJson('tiktok_info.json'));
    expect((v.id, v.platform, v.channel), ('6718335390845095173', 'tiktok', 'Scout, Suki & Stella'));
    expect(v.channelId, startsWith('MS4w'));
    expect(v.title, startsWith('Scramble up ur name'));
    expect(v.duration, const Duration(seconds: 10));
    expect((v.viewCount, v.likeCount, v.commentCount), (160500, 35200, 5473));
    expect(v.uploadDate, DateTime.utc(2019, 7, 27));
    expect(v.url, 'https://www.tiktok.com/@scout2015/video/6718335390845095173');
  });

  test('platform names are lowercase and YouTube variants collapse', () {
    expect(platformOf({'extractor_key': 'TikTok'}), 'tiktok');
    expect(platformOf({'extractor_key': 'YoutubeTab'}), 'youtube');
    expect(platformOf({'ie_key': 'Youtube'}), 'youtube');
    expect(platformOf({}), 'unknown');
  });

  test('missing fields stay null; timestamp is used when upload_date is missing', () {
    final v = videoSummary({'id': 'x', 'extractor_key': 'TikTok', 'timestamp': 1564000000});
    expect(v.title, 'x');
    expect(v.channel, isNull);
    expect(v.commentCount, isNull);
    expect(v.uploadDate, DateTime.fromMillisecondsSinceEpoch(1564000000000, isUtc: true));
  });

  test('chapters', () {
    expect(chapters(info).map((c) => (c.start, c.end, c.title)), [
      (Duration.zero, const Duration(seconds: 5), 'Intro'),
      (const Duration(seconds: 5), const Duration(seconds: 17), 'The cool thing'),
      (const Duration(seconds: 17), const Duration(seconds: 19), 'End'),
    ]);
  });

  test('flat comments: root means top level, flags and likes mapped', () {
    final c = flatComments(info);
    expect(c, hasLength(5));
    expect(c.first.parentId, isNull);
    expect(c.first.isPinned, isTrue);
    expect(c.first.likes, 4800000);
    expect(c[1].isByUploader, isTrue);
    expect(c[3].parentId, c.first.id);
    expect(c[3].timestamp, DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true));
  });

  test('comments warning: disabled vs empty with a count', () {
    expect(commentsWarning({'comment_count': 0}, CommentLimits.light)!.code, WarningCode.commentsDisabled);
    expect(commentsWarning({}, CommentLimits.light)!.code, WarningCode.commentsDisabled);
    expect(commentsWarning({'comment_count': 50}, CommentLimits.light)!.code, WarningCode.partialComments);
    expect(commentsWarning(info, CommentLimits.light), isNull);
    expect(commentsWarning({}, CommentLimits.none), isNull);
  });

  test('channel listing: kind, tabs, hasMore from the extra entry', () {
    final j = fixtureJson('channel_flat.json');
    const url = 'https://www.youtube.com/@jawed';
    final page = collectionPage(j, url: url, tab: CollectionTab.videos, limit: 2);
    expect(isCollection(j), isTrue);
    expect(page.kind, CollectionKind.channel);
    expect(page.availableTabs, CollectionTab.values.toSet());
    expect(page.entries.map((e) => e.id), ['aaaaaaaaaaa', 'bbbbbbbbbbb']);
    expect(page.hasMore, isTrue);
    expect(page.entries.first.thumbnailUrl, 'https://i.ytimg.com/vi/aaaaaaaaaaa/b.jpg');
    expect(page.entries.first.platform, 'youtube');
    expect(collectionPage(j, url: url, tab: CollectionTab.videos, limit: 3).hasMore, isFalse);
  });

  test('collection kinds: search and playlist', () {
    expect(collectionKind({'extractor_key': 'YoutubeSearch'}), CollectionKind.search);
    expect(collectionKind({'extractor_key': 'YoutubeTab', 'id': 'PL1', 'channel_id': 'UC1', 'webpage_url': 'https://www.youtube.com/playlist?list=PL1'}),
        CollectionKind.playlist);
  });

  test('filters: duration, date, reaped; unknown values pass', () {
    final page = collectionPage(fixtureJson('channel_flat.json'), url: 'u', tab: CollectionTab.videos);
    final kept = filterEntries(
      page.entries,
      ListRequest('u', minDuration: const Duration(seconds: 25), since: DateTime.utc(2010)),
      reaped: {archiveKey('youtube', 'aaaaaaaaaaa')},
    );
    // aaaa reaped, zoo too short (and too old), bbbb kept (no date given).
    expect(kept.map((e) => e.id), ['bbbbbbbbbbb']);
    final all = filterEntries(page.entries, const ListRequest('u', skipReaped: false), reaped: {archiveKey('youtube', 'aaaaaaaaaaa')});
    expect(all, hasLength(3));
  });

  test('live chat replay: text messages only, emoji shortcuts, bad lines skipped', () {
    final m = liveChat(fixtureText('live_chat.json'));
    expect(m, hasLength(2));
    expect(m.first.text, 'hello :wave:');
    expect(m.first.author, 'Viewer A');
    expect(m.first.offset, const Duration(milliseconds: 12500));
    expect(m.first.timestamp, DateTime.fromMicrosecondsSinceEpoch(1700000000000000, isUtc: true));
    expect(m.last.timestamp, isNull);
  });

  test('sponsor segments', () {
    final s = sponsorSegments({
      'sponsorblock_chapters': [
        {'start_time': 30.5, 'end_time': 60, 'category': 'sponsor'},
        {'start_time': 'bad'},
      ],
    });
    expect(s.single.start, const Duration(milliseconds: 30500));
    expect(s.single.category, 'sponsor');
  });

  test('parseYmd rejects junk', () {
    expect(parseYmd('20240229'), DateTime.utc(2024, 2, 29));
    expect(parseYmd('2024-02-29'), isNull);
    expect(parseYmd(null), isNull);
  });

  test('extras: link name, counts, sound, caption languages without machine translations', () {
    final x = videoExtras({
      'uploader': 'sample.cook',
      'uploader_id': '700',
      'channel_follower_count': 12,
      'repost_count': 3,
      'save_count': 4,
      'artist': 'Sample Band',
      'track': 'Song',
      'tags': ['bread', 5],
      'subtitles': {'ar': <Object>[], 'live_chat': <Object>[]},
      'automatic_captions': {'ar-orig': <Object>[], 'fr': <Object>[]},
    });
    expect([x.handle, x.followerCount, x.repostCount, x.saveCount, x.sound], ['sample.cook', 12, 3, 4, 'Sample Band - Song']);
    expect([x.tags, x.captionLangs, x.autoCaptionLangs], [['bread'], ['ar'], ['ar']]);
    expect(videoExtras({'uploader': 'Sample Cook', 'uploader_id': '@sample'}).handle, '@sample');
    expect([videoExtras({}).handle, videoExtras({}).sound], [null, null]);
  });
}
