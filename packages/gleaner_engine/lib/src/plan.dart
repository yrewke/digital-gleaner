// Picks the exact subtitle tracks to fetch from the info JSON. Exact keys only:
// a broad pattern like `en.*` also pulls machine translations and triggers
// HTTP 429 (seen in the spike).

import 'package:gleaner_core/gleaner_core.dart';

import 'registry.dart';

final class TrackPick {
  const TrackPick(this.key, this.lang, this.kind);

  /// yt-dlp track key, e.g. `en`, `en-orig`, `ar`, `live_chat`.
  final String key;

  /// Language as the pack shows it, e.g. `en`. `live_chat` for chat.
  final String lang;
  final TranscriptKind kind;
}

final class TrackPlan {
  const TrackPlan(this.transcripts, this.liveChatKey, this.warnings);
  final List<TrackPick> transcripts;

  /// `live_chat` when live chat is wanted and present.
  final String? liveChatKey;
  final List<ReapWarning> warnings;

  List<String> get keys => [for (final t in transcripts) t.key, ?liveChatKey];
}

Map<String, Object?> _map(Object? v) => v is Map ? v.cast<String, Object?>() : const {};

/// The video's own language: `language`, else the base of an `-orig` auto track.
String? originalLanguage(Map<String, Object?> info) {
  final lang = info['language'];
  if (lang is String && lang.isNotEmpty) return lang;
  for (final k in _map(info['automatic_captions']).keys) {
    if (k.endsWith('-orig')) return k.substring(0, k.length - 5);
  }
  return null;
}

TrackPlan planTracks(Map<String, Object?> info, ReapSettings s, List<OptionEntry> registry) {
  final manual = _map(info['subtitles']);
  final auto = _map(info['automatic_captions']);
  final orig = originalLanguage(info);
  final picks = <TrackPick>[];
  final warnings = <ReapWarning>[];

  // One track per language: when the original is English, `orig` and `en`
  // resolve to the same track and it is fetched once.
  void add(TrackPick p) {
    if (!picks.any((x) => x.key == p.key || x.lang == p.lang)) picks.add(p);
  }

  for (final wanted in s.transcriptLangs) {
    final lang = wanted == 'orig' ? orig : wanted;
    final pick = lang == null ? null : _pickLanguage(lang, orig, manual, auto);
    if (pick != null) {
      add(pick);
    } else if (wanted == 'orig') {
      warnings.add(const ReapWarning(WarningCode.noTranscript, 'orig'));
    } else {
      // A non-original language is a translation request (CONTRACTS.md 2).
      warnings.add(ReapWarning(WarningCode.translationUnavailable, wanted));
    }
  }

  final translateTo = optionValue(registry, s.advanced, 'translate_to') as String;
  if (translateTo.isNotEmpty) {
    if (auto.containsKey(translateTo) && translateTo != orig) {
      add(TrackPick(translateTo, translateTo, TranscriptKind.translated));
    } else if (!picks.any((p) => p.lang == translateTo)) {
      warnings.add(ReapWarning(WarningCode.translationUnavailable, translateTo));
    }
  }

  String? chat;
  if (optionValue(registry, s.advanced, 'live_chat') == true) {
    if (manual.containsKey('live_chat')) {
      chat = 'live_chat';
    } else {
      warnings.add(const ReapWarning(WarningCode.liveChatUnavailable));
    }
  }
  return TrackPlan(picks, chat, warnings);
}

TrackPick? _pickLanguage(String lang, String? orig, Map<String, Object?> manual, Map<String, Object?> auto) {
  // Manual first: exact key, then a regional variant such as en-US.
  for (final k in manual.keys) {
    if (k != 'live_chat' && (k == lang || k.startsWith('$lang-'))) {
      return TrackPick(k, k, TranscriptKind.manual);
    }
  }
  if (auto.containsKey('$lang-orig')) return TrackPick('$lang-orig', lang, TranscriptKind.automatic);
  if (auto.containsKey(lang)) {
    return TrackPick(lang, lang, lang == orig ? TranscriptKind.automatic : TranscriptKind.translated);
  }
  return null;
}
