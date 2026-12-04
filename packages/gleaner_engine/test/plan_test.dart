import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/plan.dart';
import 'package:gleaner_engine/src/registry.dart';

import 'helpers.dart';

Map<String, Object?> info({String? language, List<String> manual = const [], List<String> auto = const []}) => {
      'language': language,
      'subtitles': {for (final k in manual) k: []},
      'automatic_captions': {for (final k in auto) k: []},
    };

TrackPlan plan(Map<String, Object?> i, [ReapSettings s = const ReapSettings()]) => planTracks(i, s, optionRegistry);

void main() {
  test('English original: orig + en fetch one manual track', () {
    final p = plan(fixtureJson('youtube_info.json'));
    expect(p.keys, ['en']);
    expect(p.transcripts.single.kind, TranscriptKind.manual);
    expect(p.warnings, isEmpty);
  });

  test('Arabic original with auto captions: ar-orig plus the English translation', () {
    final p = plan(info(auto: ['ar-orig', 'ar', 'en', 'fr']));
    expect(p.keys, ['ar-orig', 'en']);
    expect(p.transcripts.map((t) => (t.lang, t.kind)), [('ar', TranscriptKind.automatic), ('en', TranscriptKind.translated)]);
  });

  test('manual English beats the auto translation; regional variants match', () {
    final p = plan(info(language: 'ar', manual: ['en-US'], auto: ['ar-orig', 'en']));
    expect(p.keys, ['ar-orig', 'en-US']);
    expect(p.transcripts.last.kind, TranscriptKind.manual);
  });

  test('original only setting', () {
    final p = plan(info(auto: ['ar-orig', 'en']), const ReapSettings(transcriptLangs: ReapSettings.originalOnlyTranscriptLangs));
    expect(p.keys, ['ar-orig']);
  });

  test('missing tracks become warnings, never errors', () {
    final p = plan(info());
    expect(p.keys, isEmpty);
    expect(p.warnings.map((w) => w.code), [WarningCode.noTranscript, WarningCode.translationUnavailable]);
  });

  test('translate_to adds a translated track or warns', () {
    final ok = plan(info(auto: ['en-orig', 'de']), const ReapSettings(advanced: {'translate_to': 'de'}));
    expect(ok.keys, ['en-orig', 'de']);
    expect(ok.transcripts.last.kind, TranscriptKind.translated);
    final missing = plan(info(auto: ['en-orig']), const ReapSettings(advanced: {'translate_to': 'ja'}));
    expect(missing.warnings.single.code, WarningCode.translationUnavailable);
  });

  test('live chat: key when present, warning when absent, nothing when off', () {
    expect(plan(info(manual: ['live_chat'], auto: ['en-orig']), const ReapSettings(advanced: {'live_chat': true})).liveChatKey, 'live_chat');
    final absent = plan(info(auto: ['en-orig']), const ReapSettings(advanced: {'live_chat': true}));
    expect(absent.warnings.single.code, WarningCode.liveChatUnavailable);
    expect(plan(info(manual: ['live_chat'], auto: ['en-orig'])).liveChatKey, isNull);
  });

  test('live_chat is never taken as a language track', () {
    expect(plan(info(language: 'live', manual: ['live_chat'])).keys, isEmpty);
  });

  test('originalLanguage falls back to the -orig auto track', () {
    expect(originalLanguage(info(auto: ['de', 'tr-orig'])), 'tr');
    expect(originalLanguage(info(language: 'ar')), 'ar');
    expect(originalLanguage(info()), isNull);
  });
}
