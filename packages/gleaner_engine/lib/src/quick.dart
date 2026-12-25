// Instant summary from the link alone: no network, no yt-dlp. Lets the UI
// show the id and thumbnail while the slow probe runs.

import 'package:gleaner_core/gleaner_core.dart';

final _ytId = RegExp(r'^[A-Za-z0-9_-]{11}$');
final _ytHost = RegExp(r'^(?:www\.|m\.|music\.)?youtube(?:-nocookie)?\.com$');
final _ytPath = RegExp(r'^/(?:shorts|live|embed)/([^/?#]+)');
final _tiktok = RegExp(r'^/@[^/]+/video/(\d+)');

bool isYouTube(String url) {
  if (url.startsWith('ytsearch')) return true;
  final host = Uri.tryParse(url.trim())?.host.toLowerCase();
  return host != null &&
      (host == 'youtu.be' || host == 'youtube.com' || host.endsWith('.youtube.com') ||
          host == 'youtube-nocookie.com' || host.endsWith('.youtube-nocookie.com'));
}

final _tiktokVideo = RegExp(r'^/(?:@[^/]*/(?:video|photo)/\d+|t/[^/]+|v/\d+)');

bool isTikTok(String url) {
  final host = Uri.tryParse(url.trim())?.host.toLowerCase();
  return host != null && (host == 'tiktok.com' || host.endsWith('.tiktok.com'));
}

/// The link that [GleanerEngine.list] reads as a YouTube search.
String searchUrl(String query, int max) => 'ytsearch$max:$query';

/// One TikTok video or photo post, share links included. Profiles are not.
bool isTikTokVideo(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null) return false;
  final host = u.host.toLowerCase();
  if (host == 'vm.tiktok.com' || host == 'vt.tiktok.com') return u.path.length > 1;
  return (host == 'tiktok.com' || host.endsWith('.tiktok.com')) && _tiktokVideo.hasMatch(u.path);
}

/// Null when [url] is not a single video this function recognises.
VideoSummary? quickSummary(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null || !(u.scheme == 'https' || u.scheme == 'http')) return null;
  final host = u.host.toLowerCase();

  String? ytId;
  if (host == 'youtu.be') {
    ytId = u.pathSegments.isEmpty ? null : u.pathSegments.first;
  } else if (_ytHost.hasMatch(host)) {
    ytId = u.path == '/watch' ? u.queryParameters['v'] : _ytPath.firstMatch(u.path)?.group(1);
  }
  if (ytId != null) {
    if (!_ytId.hasMatch(ytId)) return null;
    return VideoSummary(
      id: ytId,
      url: 'https://www.youtube.com/watch?v=$ytId',
      platform: 'youtube',
      title: '',
      thumbnailUrl: 'https://i.ytimg.com/vi/$ytId/hqdefault.jpg',
    );
  }

  if (host == 'tiktok.com' || host.endsWith('.tiktok.com')) {
    final m = _tiktok.firstMatch(u.path);
    if (m == null) return null;
    return VideoSummary(
      id: m[1]!,
      url: 'https://www.tiktok.com${u.path}',
      platform: 'tiktok',
      title: '',
    );
  }
  return null;
}
