// yt-dlp JSON -> gleaner_core models. Pure functions; every field read is
// defensive because platforms fill different keys.

import 'dart:convert';

import 'package:gleaner_core/gleaner_core.dart';

typedef Json = Map<String, Object?>;

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;
int? _int(Object? v) => v is num ? v.toInt() : null;
Duration? _secs(Object? v) => v is num ? Duration(microseconds: (v * 1e6).round()) : null;
DateTime? _epoch(Object? v) => v is num ? DateTime.fromMillisecondsSinceEpoch((v * 1000).round(), isUtc: true) : null;
List<Object?> _list(Object? v) => v is List ? v : const [];
Json _map(Object? v) => v is Map ? v.cast<String, Object?>() : const {};

/// `YYYYMMDD` -> UTC date.
DateTime? parseYmd(Object? v) {
  if (v is! String || !RegExp(r'^\d{8}$').hasMatch(v)) return null;
  return DateTime.utc(int.parse(v.substring(0, 4)), int.parse(v.substring(4, 6)), int.parse(v.substring(6, 8)));
}

/// `Youtube` -> `youtube`, `TikTok` -> `tiktok`, `YoutubeTab` -> `youtube`.
String platformOf(Json j) {
  final key = _str(j['extractor_key']) ?? _str(j['ie_key']) ?? _str(j['extractor']) ?? 'unknown';
  final k = key.toLowerCase().split(':').first;
  return k.startsWith('youtube') ? 'youtube' : k;
}

String? _thumb(Json j) {
  final direct = _str(j['thumbnail']);
  if (direct != null) return direct;
  final thumbs = _list(j['thumbnails']);
  return thumbs.isEmpty ? null : _str(_map(thumbs.last)['url']);
}

/// [commentTotal] overrides `comment_count`: with --write-comments yt-dlp
/// replaces it with the number of comments fetched, so a reap passes the
/// platform total read from yt-dlp's progress lines.
VideoSummary videoSummary(Json j, {String? platform, int? commentTotal}) {
  final id = _str(j['id']) ?? '';
  final p = platform ?? platformOf(j);
  return VideoSummary(
    id: id,
    url: _str(j['webpage_url']) ?? _str(j['original_url']) ?? _str(j['url']) ??
        (p == 'youtube' ? 'https://www.youtube.com/watch?v=$id' : ''),
    platform: p,
    title: _str(j['title']) ?? _str(j['fulltitle']) ?? id,
    channel: _str(j['channel']) ?? _str(j['uploader']),
    channelId: _str(j['channel_id']) ?? _str(j['uploader_id']),
    duration: _secs(j['duration']),
    viewCount: _int(j['view_count']),
    likeCount: _int(j['like_count']),
    commentCount: commentTotal ?? _int(j['comment_count']),
    uploadDate: parseYmd(j['upload_date']) ?? _epoch(j['timestamp']),
    thumbnailUrl: _thumb(j),
    isLive: j['is_live'] == true || j['live_status'] == 'is_live',
  );
}

bool isCollection(Json j) => j['_type'] == 'playlist';

CollectionKind collectionKind(Json j) {
  final key = (_str(j['extractor_key']) ?? '').toLowerCase();
  final url = _str(j['webpage_url']) ?? _str(j['original_url']) ?? '';
  if (key.contains('search') || url.startsWith('ytsearch')) return CollectionKind.search;
  final channelId = _str(j['channel_id']);
  if (channelId != null && (j['id'] == channelId || url.contains('/@') || url.contains('/channel/'))) {
    return CollectionKind.channel;
  }
  return CollectionKind.playlist;
}

/// [limit] is the caller's limit; the args asked for one extra entry.
CollectionPage collectionPage(Json j, {required String url, required CollectionTab tab, int? limit}) {
  final platform = platformOf(j);
  final all = [
    for (final e in _list(j['entries']))
      if (e is Map) videoSummary(e.cast<String, Object?>(), platform: _str(e['ie_key']) == null ? platform : null),
  ];
  final kind = collectionKind(j);
  final hasMore = limit != null && all.length > limit;
  return CollectionPage(
    url: url,
    kind: kind,
    title: _str(j['title']) ?? _str(j['channel']) ?? url,
    tab: tab,
    availableTabs: kind == CollectionKind.channel && platform == 'youtube' ? CollectionTab.values.toSet() : {tab},
    entries: hasMore ? all.sublist(0, limit) : all,
    hasMore: hasMore,
    followerCount: _int(j['channel_follower_count']),
  );
}

/// Duration and date filters on flat entries. Entries missing the field pass:
/// flat listings often omit dates, and dropping them would hide real videos.
List<VideoSummary> filterEntries(List<VideoSummary> entries, ListRequest r, {Set<String> reaped = const {}}) => [
      for (final e in entries)
        if ((r.since == null || e.uploadDate == null || !e.uploadDate!.isBefore(r.since!)) &&
            (r.minDuration == null || e.duration == null || e.duration! >= r.minDuration!) &&
            (r.maxDuration == null || e.duration == null || e.duration! <= r.maxDuration!) &&
            (!r.skipReaped || !reaped.contains(archiveKey(e.platform, e.id))))
          e,
    ];

String archiveKey(String platform, String id) => '$platform $id';

List<Chapter> chapters(Json j) => [
      for (final c in _list(j['chapters']))
        if (c is Map && c['start_time'] is num)
          Chapter(_secs(c['start_time'])!, _secs(c['end_time']) ?? _secs(c['start_time'])!, _str(c['title']) ?? ''),
    ];

/// Facts beside the summary. Machine translations are not listed as captions.
VideoExtras videoExtras(Json j) {
  final auto = _map(j['automatic_captions']).keys;
  final artists = _list(j['artists']);
  final sound = [_str(j['artist']) ?? (artists.isEmpty ? null : _str(artists.first)), _str(j['track'])].nonNulls.join(' - ');
  return VideoExtras(
    channelUrl: _str(j['channel_url']) ?? _str(j['uploader_url']),
    // YouTube has the name of the link in uploader_id, TikTok in uploader.
    handle: '${j['uploader_id']}'.startsWith('@') ? j['uploader_id'] as String : _str(j['uploader']),
    followerCount: _int(j['channel_follower_count']),
    repostCount: _int(j['repost_count']),
    saveCount: _int(j['save_count']),
    tags: _list(j['tags']).whereType<String>().toList(),
    captionLangs: [for (final k in _map(j['subtitles']).keys) if (k != 'live_chat') k],
    autoCaptionLangs: [for (final k in auto) if (k.endsWith('-orig')) k.substring(0, k.length - 5)],
    sound: sound.isEmpty ? null : sound,
  );
}

/// Flat comments; core's buildCommentTree makes the tree.
List<Comment> flatComments(Json j) => [
      for (final c in _list(j['comments']))
        if (c is Map && _str(c['id']) != null)
          Comment(
            id: c['id'] as String,
            parentId: switch (_str(c['parent'])) { null || 'root' => null, final p => p },
            text: c['text'] is String ? c['text'] as String : '',
            author: _str(c['author']),
            authorId: _str(c['author_id']),
            likes: _int(c['like_count']),
            timestamp: _epoch(c['timestamp']),
            isPinned: c['is_pinned'] == true,
            isByUploader: c['author_is_uploader'] == true,
          ),
    ];

List<SponsorSegment> sponsorSegments(Json j) => [
      for (final c in _list(j['sponsorblock_chapters']))
        if (c is Map && c['start_time'] is num && c['end_time'] is num)
          SponsorSegment(_secs(c['start_time'])!, _secs(c['end_time'])!, _str(c['category']) ?? 'sponsor'),
    ];

/// YouTube live chat replay (`r.live_chat.json`): one JSON object per line.
/// Keeps text messages only; joins emoji runs by their shortcut.
List<ChatMessage> liveChat(String jsonLines) {
  final out = <ChatMessage>[];
  for (final line in const LineSplitter().convert(jsonLines)) {
    if (line.trim().isEmpty) continue;
    final Object? row;
    try {
      row = jsonDecode(line);
    } on FormatException {
      continue;
    }
    final replay = _map(_map(row)['replayChatItemAction']);
    final offset = Duration(milliseconds: int.tryParse('${replay['videoOffsetTimeMsec']}') ?? 0);
    for (final a in _list(replay['actions'])) {
      final r = _map(_map(_map(_map(a)['addChatItemAction'])['item'])['liveChatTextMessageRenderer']);
      if (r.isEmpty) continue;
      final text = [
        for (final run in _list(_map(r['message'])['runs']))
          _str(_map(run)['text']) ?? _str(_list(_map(_map(run)['emoji'])['shortcuts']).firstOrNull) ?? '',
      ].join();
      final usec = int.tryParse('${r['timestampUsec']}');
      out.add(ChatMessage(
        offset: offset,
        text: text,
        author: _str(_map(r['authorName'])['simpleText']),
        timestamp: usec == null ? null : DateTime.fromMicrosecondsSinceEpoch(usec, isUtc: true),
      ));
    }
  }
  return out;
}

/// The comments warning, if any, for a reap that asked for comments.
/// [readable] is false when yt-dlp cannot read this platform's comments: an
/// empty list then says nothing about the video.
ReapWarning? commentsWarning(Json j, CommentLimits limits, {bool readable = true}) {
  if (limits.isNone) return null;
  final got = _list(j['comments']).length;
  if (got == 0) {
    final count = _int(j['comment_count']);
    if (!readable) return count == 0 ? null : ReapWarning(WarningCode.partialComments, '0 of ${count ?? 'unknown'}');
    return count == null || count == 0 ? const ReapWarning(WarningCode.commentsDisabled) : const ReapWarning(WarningCode.partialComments, '0');
  }
  return null;
}
