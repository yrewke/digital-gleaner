// Advanced option registry: one entry per option. The UI renders the specs;
// the engine turns values into yt-dlp arguments.
//
// toArgs is used for the extraction run (info + comments). Options that pick
// subtitle tracks (translate_to, live_chat) return [] here: the transcript
// planner in plan.dart reads them by id, because yt-dlp takes one --sub-langs.

import 'package:gleaner_core/gleaner_core.dart';

List<String> _none(Object _) => const [];

final List<OptionEntry> optionRegistry = [
  OptionEntry(
    const OptionSpec(
      id: 'chapters',
      type: OptionType.toggle,
      section: OptionSection.text,
      labelKey: 'opt.chapters.label',
      hintKey: 'opt.chapters.hint',
      defaultValue: true,
    ),
    _none, // chapters come free with the info JSON; the parser drops them when off
  ),
  OptionEntry(
    const OptionSpec(
      id: 'translate_to',
      type: OptionType.language,
      section: OptionSection.text,
      labelKey: 'opt.translate_to.label',
      hintKey: 'opt.translate_to.hint',
      defaultValue: '',
      platforms: {'youtube'},
    ),
    _none, // planner adds the translated auto-caption track
  ),
  OptionEntry(
    const OptionSpec(
      id: 'live_chat',
      type: OptionType.toggle,
      section: OptionSection.live,
      labelKey: 'opt.live_chat.label',
      hintKey: 'opt.live_chat.hint',
      defaultValue: false,
      platforms: {'youtube'},
    ),
    _none, // planner adds the live_chat track
  ),
  OptionEntry(
    const OptionSpec(
      id: 'sponsorblock',
      type: OptionType.toggle,
      section: OptionSection.text,
      labelKey: 'opt.sponsorblock.label',
      hintKey: 'opt.sponsorblock.hint',
      defaultValue: false,
      platforms: {'youtube'},
      sendsDataTo: 'sponsor.ajay.app',
    ),
    // Marks segments into the info JSON (sponsorblock_chapters). With
    // --skip-download the FFmpeg chapter step never runs.
    (v) => v == true ? const ['--sponsorblock-mark', 'all'] : const [],
  ),
];

/// The value for [id]: the user's value when valid, else the spec default.
Object optionValue(List<OptionEntry> registry, Map<String, Object> advanced, String id) {
  final spec = registry.firstWhere((e) => e.spec.id == id).spec;
  final v = advanced[id];
  return v != null && spec.accepts(v) ? v : spec.defaultValue;
}

/// Extraction-run arguments for every known option. Unknown ids are ignored.
List<String> optionArgs(List<OptionEntry> registry, Map<String, Object> advanced) => [
      for (final e in registry) ...e.toArgs(optionValue(registry, advanced, e.spec.id)),
    ];
