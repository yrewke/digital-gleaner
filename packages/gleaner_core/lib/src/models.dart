// Digital Gleaner contract draft (P0-A). Pure Dart: no Flutter, no yt-dlp.
// Times inside the app are Duration. Wall-clock times are UTC DateTime.

/// A video as shown on the video page, a collection row or the queue.
final class VideoSummary {
  /// Describes a video with its identity, title, and any available metadata.
  const VideoSummary({
    required this.id,
    required this.url,
    required this.platform,
    required this.title,
    this.channel,
    this.channelId,
    this.duration,
    this.viewCount,
    this.likeCount,
    this.commentCount,
    this.uploadDate,
    this.thumbnailUrl,
    this.isLive = false,
  });

  /// Platform video id, e.g. `dQw4w9WgXcQ`.
  final String id;

  /// Canonical page URL of the video.
  final String url;

  /// Lowercase platform name, e.g. `youtube`, `tiktok`. Display and icon only.
  final String platform;
  final String title;
  final String? channel;
  final String? channelId;
  final Duration? duration;
  final int? viewCount;
  final int? likeCount;

  /// Platform's total comment count, for "1,000 of 6,412". Not the reaped count.
  final int? commentCount;
  final DateTime? uploadDate;

  /// Displayed only, never saved.
  final String? thumbnailUrl;
  final bool isLive;
}

/// Kinds of video collections.
enum CollectionKind { channel, playlist, search }

/// Tabs available in a collection.
enum CollectionTab { videos, shorts, live }

/// One page of a channel, playlist or search, listed fast (flat).
final class CollectionPage {
  /// Records the listed entries, available tabs, and whether more entries exist.
  const CollectionPage({
    required this.url,
    required this.kind,
    required this.title,
    required this.tab,
    required this.availableTabs,
    required this.entries,
    required this.hasMore,
    this.followerCount,
  });

  final String url;
  final CollectionKind kind;
  final String title;
  final CollectionTab tab;
  final Set<CollectionTab> availableTabs;

  /// Flat entries: id, url, title and whatever the platform gives cheaply.
  final List<VideoSummary> entries;

  /// True when the source holds more entries than [entries] after filters.
  final bool hasMore;

  /// Followers of the channel, when the platform says.
  final int? followerCount;
}

/// What a pasted or shared link turned out to be.
sealed class Probe {
  /// Initializes the shared base for link probe results.
  const Probe();
}

/// A probe result for a single video.
final class VideoProbe extends Probe {
  /// Wraps the summary of a single video.
  const VideoProbe(this.video);
  final VideoSummary video;
}

/// A probe result for a collection.
final class CollectionProbe extends Probe {
  /// Wraps the first page returned for a collection link.
  const CollectionProbe(this.page);
  final CollectionPage page;
}

/// Sources of transcript text.
enum TranscriptKind { manual, automatic, translated }

/// A timed segment of transcript text.
final class Cue {
  /// Records text with its start and end offsets.
  const Cue(this.start, this.end, this.text);
  final Duration start;
  final Duration end;

  /// Plain text: no VTT tags, no duplicate rolling lines.
  final String text;
}

/// A transcript and its timed cues.
final class Transcript {
  /// Groups timed cues by language and transcript kind.
  const Transcript({
    required this.lang,
    required this.kind,
    required this.cues,
    this.name,
  });

  /// BCP 47 tag as the platform gives it, e.g. `ar`, `en-US`.
  final String lang;
  final TranscriptKind kind;
  final String? name;
  final List<Cue> cues;
}

/// A named time range in a video.
final class Chapter {
  /// Records a chapter title and its time range.
  const Chapter(this.start, this.end, this.title);
  final Duration start;
  final Duration end;
  final String title;
}

/// A comment and its replies.
final class Comment {
  /// Records a comment with optional author, thread, and engagement metadata.
  const Comment({
    required this.id,
    required this.text,
    this.parentId,
    this.author,
    this.authorId,
    this.likes,
    this.timestamp,
    this.isPinned = false,
    this.isByUploader = false,
    this.replies = const [],
  });

  final String id;

  /// Null for a top-level comment.
  final String? parentId;
  final String text;
  final String? author;
  final String? authorId;
  final int? likes;
  final DateTime? timestamp;
  final bool isPinned;
  final bool isByUploader;

  /// Filled by the comment tree builder. Platforms have two levels only.
  final List<Comment> replies;
}

/// A message from a live chat.
final class ChatMessage {
  /// Records a live chat message at an offset from the video start.
  const ChatMessage({
    required this.offset,
    required this.text,
    this.author,
    this.timestamp,
  });

  /// Offset from video start.
  final Duration offset;
  final String text;
  final String? author;
  final DateTime? timestamp;
}

/// A categorized time range identified as sponsored content.
final class SponsorSegment {
  /// Records the time range and category reported by SponsorBlock.
  const SponsorSegment(this.start, this.end, this.category);
  final Duration start;
  final Duration end;

  /// SponsorBlock category, e.g. `sponsor`, `selfpromo`.
  final String category;
}

/// A non-fatal problem in one reap, e.g. comments turned off.
final class ReapWarning {
  /// Records a warning code and optional details.
  const ReapWarning(this.code, [this.detail]);
  final WarningCode code;
  final String? detail;
}

/// Kinds of warnings reported during a reap.
enum WarningCode {
  commentsDisabled,
  noTranscript,
  translationUnavailable,
  liveChatUnavailable,
  sponsorBlockFailed,
  partialComments,
}

/// Public facts beside the summary that some platforms give. Not in the pack;
/// for callers that report on one video.
final class VideoExtras {
  /// Records whatever the platform gave; the rest stays null or empty.
  const VideoExtras({
    this.channelUrl,
    this.handle,
    this.followerCount,
    this.repostCount,
    this.saveCount,
    this.tags = const [],
    this.captionLangs = const [],
    this.autoCaptionLangs = const [],
    this.sound,
  });

  final String? channelUrl;

  /// The channel's public name in links, e.g. `@jawed`.
  final String? handle;
  final int? followerCount;
  final int? repostCount;
  final int? saveCount;
  final List<String> tags;

  /// Languages with captions written by a person.
  final List<String> captionLangs;

  /// The video's own language when it has automatic captions.
  final List<String> autoCaptionLangs;

  /// Artist and title of the music track.
  final String? sound;
}

/// Everything reaped from one video. The pack holds one or more.
final class Reap {
  /// Combines the request and returned text for one video.
  const Reap({
    required this.video,
    required this.reapedAt,
    required this.engineVersion,
    this.producedBy,
    required this.request,
    this.description,
    this.transcripts = const [],
    this.chapters = const [],
    this.comments = const [],
    this.liveChat = const [],
    this.sponsorSegments = const [],
    this.warnings = const [],
    this.extras = const VideoExtras(),
  });

  final VideoSummary video;
  final DateTime reapedAt;

  /// Version of the tool that produced this reap, e.g. `2026.11.23`.
  final String engineVersion;

  /// Name and version of that tool when it is not yt-dlp. For the pack only:
  /// core and UI never decide anything by it.
  final String? producedBy;

  /// The request as the user made it, for the pack's `options` block.
  final ReapSettings request;
  final String? description;
  final List<Transcript> transcripts;
  final List<Chapter> chapters;

  /// Top-level comments, each with its replies.
  final List<Comment> comments;
  final List<ChatMessage> liveChat;
  final List<SponsorSegment> sponsorSegments;
  final List<ReapWarning> warnings;
  final VideoExtras extras;
}

// ---------------------------------------------------------------- requests

/// Comment limits. Null means "all".
final class CommentLimits {
  /// Caps top-level comments and replies per thread independently.
  const CommentLimits({this.top, this.repliesPer});
  final int? top;
  final int? repliesPer;

  static const none = CommentLimits(top: 0, repliesPer: 0);
  static const light = CommentLimits(top: 100, repliesPer: 0);
  static const standard = CommentLimits(top: 1000, repliesPer: 10);
  static const full = CommentLimits();

  /// Whether the limits exclude all comments.
  bool get isNone => top == 0;
}

/// Preset limits for collecting comments.
enum CommentPreset {
  none(CommentLimits.none),
  light(CommentLimits.light),
  standard(CommentLimits.standard),
  full(CommentLimits.full),
  custom(null);

  /// Associates the preset with fixed limits when it defines them.
  const CommentPreset(this.limits);

  /// Null for [custom]: the request carries its own limits.
  final CommentLimits? limits;
}

/// What to reap from one video. Shared by the video page, share sheet and queue.
final class ReapSettings {
  /// Sets comment limits, transcript languages, and advanced options.
  const ReapSettings({
    this.preset = CommentPreset.standard,
    this.customLimits,
    this.transcriptLangs = defaultTranscriptLangs,
    this.advanced = const {},
  }) : assert(preset != CommentPreset.custom || customLimits != null);

  final CommentPreset preset;
  final CommentLimits? customLimits;

  /// Wanted transcript languages. `orig` = the video's own language.
  /// Owner decision 2026-12-04: original and English by default. When the
  /// original is English the engine fetches it once. The settings switch
  /// "Original language only" sets [originalOnlyTranscriptLangs].
  final List<String> transcriptLangs;

  static const defaultTranscriptLangs = ['orig', 'en'];
  static const originalOnlyTranscriptLangs = ['orig'];

  /// Advanced option values by option id. See `options.dart`.
  /// Unknown ids are ignored; missing ids take the option default.
  final Map<String, Object> advanced;

  /// The comment limits selected by the preset or custom settings.
  CommentLimits get limits => preset.limits ?? customLimits!;
}

/// A request to collect text from a video.
final class ReapRequest {
  /// Pairs a video URL with the settings for the reap.
  const ReapRequest(this.url, [this.settings = const ReapSettings()]);
  final String url;
  final ReapSettings settings;
}

/// A request for a page of collection entries.
final class ListRequest {
  /// Selects a collection tab, a page size, and optional filters.
  const ListRequest(
    this.url, {
    this.tab = CollectionTab.videos,
    this.limit = 50,
    this.since,
    this.minDuration,
    this.maxDuration,
    this.skipReaped = true,
  });

  final String url;
  final CollectionTab tab;

  /// Newest first. Null = no limit.
  final int? limit;
  final DateTime? since;
  final Duration? minDuration;
  final Duration? maxDuration;

  /// Leave out videos this device already reaped.
  final bool skipReaped;
}

// ------------------------------------------------------------ progress

/// Stages of a reap operation.
enum ReapStage { info, description, transcript, comments, liveChat, extras, done }

/// An event emitted during a reap.
sealed class ReapEvent {
  /// Initializes the shared base for reap events.
  const ReapEvent();
}

/// Progress through a reap stage.
final class ReapProgress extends ReapEvent {
  /// Reports a stage and its item counts when known.
  const ReapProgress(this.stage, {this.done, this.total});
  final ReapStage stage;

  /// Item counts inside the stage when known, e.g. comments so far.
  final int? done;
  final int? total;
}

/// Always the last event of a successful reap.
final class ReapDone extends ReapEvent {
  /// Carries the completed reap as the last event.
  const ReapDone(this.reap);
  final Reap reap;
}

// ------------------------------------------------------------- errors

/// Kinds of errors reported by the engine.
enum ErrorCode {
  /// No supported link in the text.
  unsupportedLink,

  /// Private, removed, geo-blocked or not yet live.
  unavailable,

  /// Age-restricted or members-only. We never sign in by default.
  needsSignIn,

  /// HTTP 429 or a platform rate-limit message.
  rateLimited,
  network,

  /// yt-dlp missing, failed to start, or failed its smoke test.
  engineBroken,
  cancelled,
  unknown,
}

/// The only error type that leaves the engine. The UI maps [code] to text.
final class GleanerError implements Exception {
  /// Records a typed error with optional platform and retry details.
  const GleanerError(this.code, {this.platform, this.retryAfter, this.detail});
  final ErrorCode code;
  final String? platform;

  /// For [ErrorCode.rateLimited] when the platform says so.
  final Duration? retryAfter;

  /// Raw engine message for the diagnostics screen only. Never parse it in UI.
  final String? detail;

  /// Returns a readable description of the error.
  @override
  String toString() => 'GleanerError(${code.name}${detail == null ? '' : ': $detail'})';
}
