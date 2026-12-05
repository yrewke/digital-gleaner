/// Deterministic fixtures for tests and UI development.
library;

import 'dart:collection';

import 'gleaner_core.dart';

const _version = '2026.11.23';
const _channel = 'Gleaner Sample Channel';
const _channelUrl = 'https://www.youtube.com/@gleaner-example';
final _sampleDate = DateTime.utc(2026, 12, 3, 18, 9, 41);

final _videos = List<VideoSummary>.generate(12, (index) {
  final id = 'gleaner${(index + 1).toString().padLeft(4, '0')}';
  return VideoSummary(
    id: id,
    url: index < 8
        ? 'https://www.youtube.com/watch?v=$id'
        : 'https://www.youtube.com/shorts/$id',
    platform: 'youtube',
    title: switch (index) {
      0 => 'كيف نقرأ النصوص الرقمية؟',
      1 => 'A quick guide to digital archives',
      _ => 'Sample video ${index + 1}',
    },
    channel: _channel,
    channelId: 'gleaner-example',
    duration: Duration(seconds: index < 8 ? 213 + index : 30 + index),
    viewCount: 1000 - index,
    likeCount: 10,
    uploadDate: DateTime.utc(2026, 12, 3 - index),
  );
});

/// In-memory engine that serves deterministic fixtures without network calls.
class FakeGleanerEngine implements GleanerEngine {
  /// Sets the delay between progress events and an optional one-shot error.
  FakeGleanerEngine({
    this.step = const Duration(milliseconds: 300),
    GleanerError? nextError,
  }) : _nextError = nextError;

  final Duration step;
  final _reaped = <String>{};
  GleanerError? _nextError;

  /// Builds a preview for a known fixture video.
  @override
  VideoSummary? quickSummary(String url) {
    final video = _findVideo(url);
    if (video == null) return null;
    return VideoSummary(
      id: video.id,
      url: video.url,
      platform: video.platform,
      title: '',
      thumbnailUrl: 'https://i.ytimg.com/vi/${video.id}/hqdefault.jpg',
    );
  }

  /// Resolves the fixture channel or returns a fixture video.
  @override
  Future<Probe> probe(String url) async {
    _throwPendingError();
    final uri = Uri.tryParse(url);
    if (uri != null && uri.pathSegments.firstOrNull == '@gleaner-example') {
      final tab = uri.pathSegments.last == 'shorts'
          ? CollectionTab.shorts
          : CollectionTab.videos;
      return CollectionProbe(_page(ListRequest(url, tab: tab)));
    }
    return VideoProbe(_videoFor(url));
  }

  /// Lists fixture videos using the requested tab, filters, and limit.
  @override
  Future<CollectionPage> list(ListRequest request) async {
    _throwPendingError();
    return _page(request);
  }

  CollectionPage _page(ListRequest request) {
    final videos = switch (request.tab) {
      CollectionTab.videos => _videos.take(8),
      CollectionTab.shorts => _videos.skip(8),
      CollectionTab.live => const <VideoSummary>[],
    };
    final matches = videos.where((video) {
      final duration = video.duration!;
      return (!request.skipReaped || !_reaped.contains(video.id)) &&
          (request.since == null ||
              !video.uploadDate!.isBefore(request.since!)) &&
          (request.minDuration == null || duration >= request.minDuration!) &&
          (request.maxDuration == null || duration <= request.maxDuration!);
    }).toList();
    final requestedLimit = request.limit ?? matches.length;
    final limit = requestedLimit < 0 ? 0 : requestedLimit;
    return CollectionPage(
      url: _channelUrl,
      kind: CollectionKind.channel,
      title: _channel,
      tab: request.tab,
      availableTabs: const {CollectionTab.videos, CollectionTab.shorts},
      entries: matches.take(limit).toList(),
      hasMore: matches.length > limit,
    );
  }

  /// Emits each reap stage, then a sample result using the request settings.
  @override
  Stream<ReapEvent> reap(ReapRequest request) async* {
    _throwPendingError();
    for (final stage in ReapStage.values) {
      yield ReapProgress(stage);
      if (step > Duration.zero) await Future<void>.delayed(step);
    }
    final video = _videoFor(request.url);
    final result = _sampleReap(video, request.settings);
    _reaped.add(video.id);
    yield ReapDone(result);
  }

  /// The advanced options available in the fixture engine.
  @override
  List<OptionSpec> get options => const [
    OptionSpec(
      id: 'chapters',
      type: OptionType.toggle,
      section: OptionSection.text,
      labelKey: 'opt.chapters.label',
      hintKey: 'opt.chapters.hint',
      defaultValue: true,
    ),
    OptionSpec(
      id: 'translate_to',
      type: OptionType.language,
      section: OptionSection.text,
      labelKey: 'opt.translate_to.label',
      hintKey: 'opt.translate_to.hint',
      defaultValue: '',
      platforms: {'youtube'},
    ),
    OptionSpec(
      id: 'live_chat',
      type: OptionType.toggle,
      section: OptionSection.live,
      labelKey: 'opt.live_chat.label',
      hintKey: 'opt.live_chat.hint',
      defaultValue: false,
      platforms: {'youtube'},
    ),
    OptionSpec(
      id: 'sponsorblock',
      type: OptionType.toggle,
      section: OptionSection.text,
      labelKey: 'opt.sponsorblock.label',
      hintKey: 'opt.sponsorblock.hint',
      defaultValue: false,
      platforms: {'youtube'},
      sendsDataTo: 'sponsor.ajay.app',
    ),
  ];

  /// Reports the fixture version as ready unless a pending error is set.
  @override
  Future<EngineStatus> status() async {
    _throwPendingError();
    return const EngineStatus(version: _version, ready: true);
  }

  /// Simulates an update check that finds the fixture version up to date.
  @override
  Stream<UpdateEvent> update() async* {
    _throwPendingError();
    yield const UpdateProgress(UpdateStage.checking);
    if (step > Duration.zero) await Future<void>.delayed(step);
    yield const UpdateFinished(UpdateOutcome.upToDate, _version);
  }

  void _throwPendingError() {
    final error = _nextError;
    _nextError = null;
    if (error != null) throw error;
  }
}

VideoSummary _videoFor(String url) => _findVideo(url) ?? _videos.first;

VideoSummary? _findVideo(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      !const {
        'www.youtube.com',
        'youtube.com',
        'youtu.be',
      }.contains(uri.host)) {
    return null;
  }
  final id = uri.queryParameters['v'] ?? uri.pathSegments.lastOrNull;
  return _videos.where((video) => video.id == id).firstOrNull;
}

/// Returns a fixture reap for the first video with the default options.
Reap sampleReap() => _sampleReap(_videos.first, const ReapSettings());

/// Returns a single-video pack with a fixed date and app version.
Pack samplePack() =>
    Pack(created: _sampleDate, appVersion: '1.0.0', reaps: [sampleReap()]);

Reap _sampleReap(VideoSummary video, ReapSettings settings) {
  final originalIsArabic = video.id == _videos.first.id;
  const arabic = Transcript(
    lang: 'ar',
    kind: TranscriptKind.automatic,
    cues: [
      Cue(Duration(milliseconds: 1250), Duration(seconds: 3), 'مرحبًا بكم.'),
      Cue(Duration(seconds: 3), Duration(seconds: 6), 'لنقرأ معًا.'),
    ],
  );
  final english = Transcript(
    lang: 'en',
    kind: originalIsArabic ? TranscriptKind.translated : TranscriptKind.manual,
    cues: const [
      Cue(Duration(milliseconds: 1250), Duration(seconds: 3), 'Welcome.'),
      Cue(Duration(seconds: 3), Duration(seconds: 6), 'Let’s read together.'),
    ],
  );
  final languages = settings.transcriptLangs
      .map((lang) => lang == 'orig' ? (originalIsArabic ? 'ar' : 'en') : lang)
      .toSet();
  final comments = [
    for (var i = 1; i <= 20; i++) ...[
      Comment(
        id: 'comment-$i',
        text: 'Sample comment $i',
        author: 'Reader $i',
        likes: i,
        timestamp: _sampleDate,
      ),
      for (var j = 1; j <= 2; j++)
        Comment(
          id: 'comment-$i-reply-$j',
          parentId: 'comment-$i',
          text: 'Sample reply $j',
          author: _channel,
          likes: 1,
          timestamp: _sampleDate,
          isByUploader: true,
        ),
    ],
  ];
  return Reap(
    video: video,
    reapedAt: _sampleDate,
    engineVersion: _version,
    request: settings,
    description: 'A short example about reading digital archives.',
    transcripts: [
      for (final lang in languages)
        if (lang == 'en')
          english
        else if (lang == 'ar' && originalIsArabic)
          arabic,
    ],
    chapters: settings.advanced['chapters'] == false
        ? const []
        : const [
            Chapter(Duration.zero, Duration(seconds: 12), 'Introduction'),
            Chapter(
              Duration(seconds: 12),
              Duration(seconds: 25),
              'Reading the archive',
            ),
          ],
    comments: buildCommentTree(comments, settings.limits),
  );
}
