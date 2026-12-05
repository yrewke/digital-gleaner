// Advanced option registry shape. The UI renders the advanced screen from a
// List<OptionSpec>. Specs carry no yt-dlp flags: the engine pairs each spec
// with its flag mapping in one registry entry (see gleaner_engine).

/// Supported types of advanced option values.
enum OptionType { toggle, choice, language, number, text }

/// Sections of the advanced screen, in display order.
enum OptionSection { text, live, network }

/// A selectable value and its label key.
final class OptionChoice {
  /// Pairs a stored choice value with its localisation key.
  const OptionChoice(this.value, this.labelKey);
  final String value;
  final String labelKey;
}

/// The display and validation rules for an advanced option.
final class OptionSpec {
  /// Describes an advanced option and the values it accepts.
  const OptionSpec({
    required this.id,
    required this.type,
    required this.section,
    required this.labelKey,
    required this.defaultValue,
    this.hintKey,
    this.choices = const [],
    this.min,
    this.max,
    this.platforms,
    this.sendsDataTo,
  });

  /// Stable id, stored in settings and packs, e.g. `chapters`.
  /// Never rename; add a new id instead.
  final String id;
  final OptionType type;
  final OptionSection section;

  /// Localisation keys owned by gleaner_ui, e.g. `opt.chapters.label`.
  final String labelKey;
  final String? hintKey;

  /// bool for toggle, String for choice/language/text, int for number.
  final Object defaultValue;
  final List<OptionChoice> choices;
  final int? min;
  final int? max;

  /// Platforms where the option works, e.g. {'youtube'}. Null = all.
  final Set<String>? platforms;

  /// Third party the option contacts, e.g. `sponsor.ajay.app`. The UI shows
  /// a privacy note for any option with this set. Must default to off.
  final String? sendsDataTo;

  /// True when [value] has the right type and range for this option.
  bool accepts(Object value) => switch (type) {
        OptionType.toggle => value is bool,
        OptionType.number => value is int &&
            (min == null || value >= min!) &&
            (max == null || value <= max!),
        OptionType.choice => value is String && choices.any((c) => c.value == value),
        OptionType.language || OptionType.text => value is String,
      };
}
