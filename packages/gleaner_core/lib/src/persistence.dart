import 'models.dart';

/// Orders reads and writes even when the caller issues commands concurrently.
final class StoreOperations {
  Future<void> _pending = Future<void>.value();

  /// Runs an operation after previously scheduled operations finish.
  Future<T> run<T>(Future<T> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }
}

/// Copies settings with immutable language and advanced option collections.
ReapSettings freezeReapSettings(
  ReapSettings settings, {
  List<String>? transcriptLangs,
}) => ReapSettings(
  preset: settings.preset,
  customLimits: settings.customLimits,
  transcriptLangs: List.unmodifiable(
    transcriptLangs ?? settings.transcriptLangs,
  ),
  advanced: Map.unmodifiable(settings.advanced),
);

/// Encodes reap settings as a JSON-compatible map.
Map<String, Object?> reapSettingsToJson(ReapSettings settings) {
  final limits = settings.customLimits;
  return {
    'preset': settings.preset.name,
    'customLimits': limits == null
        ? null
        : {'top': limits.top, 'repliesPer': limits.repliesPer},
    'transcriptLangs': settings.transcriptLangs,
    'advanced': settings.advanced,
  };
}

/// Decodes reap settings from a JSON-compatible map.
ReapSettings reapSettingsFromJson(Map<String, dynamic> json) {
  final limits = json['customLimits'] as Map<String, dynamic>?;
  return ReapSettings(
    preset: CommentPreset.values.byName(json['preset'] as String),
    customLimits: limits == null
        ? null
        : CommentLimits(
            top: limits['top'] as int?,
            repliesPer: limits['repliesPer'] as int?,
          ),
    transcriptLangs: List<String>.unmodifiable(json['transcriptLangs'] as List),
    advanced: Map<String, Object>.unmodifiable(json['advanced'] as Map),
  );
}

/// Encodes a video summary as a JSON-compatible map.
Map<String, Object?> videoSummaryToJson(VideoSummary video) => {
  'id': video.id,
  'url': video.url,
  'platform': video.platform,
  'title': video.title,
  'channel': video.channel,
  'channelId': video.channelId,
  'durationUs': video.duration?.inMicroseconds,
  'viewCount': video.viewCount,
  'likeCount': video.likeCount,
  'commentCount': video.commentCount,
  'uploadDate': video.uploadDate?.toUtc().toIso8601String(),
  'thumbnailUrl': video.thumbnailUrl,
  'isLive': video.isLive,
};

/// Decodes a video summary from a JSON-compatible map.
VideoSummary videoSummaryFromJson(Map<String, dynamic> json) {
  final duration = json['durationUs'] as int?;
  final uploadDate = json['uploadDate'] as String?;
  return VideoSummary(
    id: json['id'] as String,
    url: json['url'] as String,
    platform: json['platform'] as String,
    title: json['title'] as String,
    channel: json['channel'] as String?,
    channelId: json['channelId'] as String?,
    duration: duration == null ? null : Duration(microseconds: duration),
    viewCount: json['viewCount'] as int?,
    likeCount: json['likeCount'] as int?,
    commentCount: json['commentCount'] as int?,
    uploadDate: uploadDate == null ? null : DateTime.parse(uploadDate).toUtc(),
    thumbnailUrl: json['thumbnailUrl'] as String?,
    isLive: json['isLive'] as bool,
  );
}
