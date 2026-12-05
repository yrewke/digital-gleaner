import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../components/g_button.dart';
import '../components/g_input_field.dart';
import '../components/g_option_row.dart';
import '../components/g_section_label.dart';
import '../components/g_toggle.dart';
import '../icon.dart';
import '../scope.dart';
import '../strings.dart';
import '../components/g_type_confirm.dart';
import '../tokens.dart';
import 'settings_layout.dart';

class AdvancedScreen extends StatefulWidget {
  const AdvancedScreen({
    super.key,
    this.platform,
    this.initialValues = const {},
  });

  final String? platform;
  final Map<String, Object> initialValues;

  @override
  State<AdvancedScreen> createState() => _AdvancedScreenState();
}

class _AdvancedScreenState extends State<AdvancedScreen> {
  final _values = <String, Object>{};
  final _fields = <String, TextEditingController>{};
  final _errors = <String>{};
  bool _initialized = false;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    for (final spec in GleanerScope.of(context).engine.options) {
      final initial = widget.initialValues[spec.id];
      final value = initial != null && spec.accepts(initial)
          ? initial
          : spec.defaultValue;
      _values[spec.id] = value;
      if (spec.type == OptionType.number || spec.type == OptionType.text) {
        _fields[spec.id] = TextEditingController(text: value.toString());
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _enabled(OptionSpec spec) =>
      widget.platform == null ||
      spec.platforms == null ||
      spec.platforms!.contains(widget.platform);

  String _label(GStrings strings, OptionSpec spec) => strings.t(spec.labelKey);

  String _language(GStrings strings, String tag) =>
      tag.isEmpty ? strings.t('sbOff') : (GStrings.languageNames[tag] ?? tag);

  Future<bool> _confirm(OptionSpec spec, Object value) async {
    final host = spec.sendsDataTo;
    if (host == null || value == spec.defaultValue) return true;
    final services = GleanerScope.of(context);
    if (await services.hasOptionConsent(spec.id)) return true;
    if (!mounted) return false;
    final strings = GStrings.of(context);
    final allowed = await showDialog<bool>(
      context: context,
      animationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (dialog) => Dialog(
        backgroundColor: GTokens.of(dialog).bg,
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(GTokens.space20),
          child: GTypeConfirm(
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: GTokens.space12,
              children: [
                Text(
                  _label(strings, spec),
                  style: Theme.of(dialog).textTheme.titleLarge,
                ),
                Text(
                  strings.withValue(
                    'advanced.privacy',
                    GStrings.isolateLtr(host),
                  ),
                ),
              ],
            ),
            word: strings.t('advanced.confirmWord'),
            confirmLabel: strings.t('advanced.allow'),
            onCancel: () => Navigator.pop(dialog, false),
            onConfirmed: () => Navigator.pop(dialog, true),
          ),
        ),
      ),
    );
    if (allowed != true) return false;
    await services.allowOption(spec.id);
    return true;
  }

  Future<void> _change(OptionSpec spec, Object value) async {
    if (_busy || !spec.accepts(value)) return;
    setState(() => _busy = true);
    try {
      if (await _confirm(spec, value) && mounted) {
        setState(() => _values[spec.id] = value);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseLanguage(OptionSpec spec) async {
    final strings = GStrings.of(context);
    final current = _values[spec.id]! as String;
    final value = await showDialog<String>(
      context: context,
      animationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (dialog) => SimpleDialog(
        title: Text(_label(strings, spec)),
        children: [
          for (final tag in {'', ...GStrings.languageNames.keys, current})
            InkWell(
              onTap: () => Navigator.pop(dialog, tag),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: GTokens.space16,
                ),
                child: GOptionRow(
                  label: _language(strings, tag),
                  selected: tag == current,
                ),
              ),
            ),
        ],
      ),
    );
    if (value != null && mounted) await _change(spec, value);
  }

  Future<void> _apply(List<OptionSpec> specs) async {
    final values = <String, Object>{};
    setState(_errors.clear);
    for (final spec in specs.where(_enabled)) {
      final input = _fields[spec.id]?.text;
      final value = switch (spec.type) {
        OptionType.number => int.tryParse(GTokens.westernDigits(input!)),
        OptionType.text => input,
        _ => _values[spec.id],
      };
      if (value == null || !spec.accepts(value)) {
        setState(() => _errors.add(spec.id));
      } else if (value != spec.defaultValue) {
        values[spec.id] = value;
      }
    }
    if (_errors.isNotEmpty) return;

    setState(() => _busy = true);
    try {
      for (final spec in specs) {
        final value = values[spec.id];
        if (value != null && !await _confirm(spec, value)) return;
        if (!mounted) return;
      }
      Navigator.pop(context, values);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Widget> _option(GStrings strings, OptionSpec spec) {
    final enabled = _enabled(spec) && !_busy;
    final value = _values[spec.id]!;
    final label = _label(strings, spec);
    final hint = [
      if (spec.type == OptionType.language) _language(strings, value as String),
      if (spec.hintKey case final key?) strings.t(key),
      if (spec.platforms case final platforms?)
        strings.withValue(
          'advanced.platforms',
          GStrings.isolateLtr(platforms.join(', ')),
        ),
      if (spec.sendsDataTo case final host?)
        strings.withValue('advanced.privacy', GStrings.isolateLtr(host)),
      if (spec.min case final min?) strings.withValue('advanced.min', min),
      if (spec.max case final max?) strings.withValue('advanced.max', max),
    ].join('\n');

    final row = GOptionRow(
      label: label,
      hint: hint.isEmpty ? null : hint,
      trailing: switch (spec.type) {
        OptionType.toggle => GToggle(
          label: label,
          value: value as bool,
          onChanged: enabled ? (value) => _change(spec, value) : null,
        ),
        OptionType.language => const GIcon('chevron-right', size: 16),
        _ => null,
      },
    );

    return [
      if (spec.type == OptionType.language)
        InkWell(onTap: enabled ? () => _chooseLanguage(spec) : null, child: row)
      else
        row,
      if (spec.type == OptionType.choice)
        for (final choice in spec.choices)
          Semantics(
            selected: choice.value == value,
            child: InkWell(
              onTap: enabled ? () => _change(spec, choice.value) : null,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: GTokens.space16,
                ),
                child: GOptionRow(
                  label: strings.t(choice.labelKey),
                  selected: choice.value == value,
                ),
              ),
            ),
          ),
      if (_fields[spec.id] case final controller?)
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            vertical: GTokens.space8,
          ),
          child: GInputField(
            key: ValueKey(spec.id),
            label: label,
            hint: '',
            controller: controller,
            enabled: enabled,
            error: _errors.contains(spec.id)
                ? strings.t('advanced.invalid')
                : null,
            keyboardType: spec.type == OptionType.number
                ? const TextInputType.numberWithOptions(signed: true)
                : TextInputType.text,
            textDirection: spec.type == OptionType.number
                ? TextDirection.ltr
                : Directionality.of(context),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final specs = GleanerScope.of(context).engine.options;
    return SettingsLayout(
      title: strings.t('adv'),
      close: true,
      footer: GButton(
        label: strings.t('apply'),
        shortcut: strings.t('shortcut.enter'),
        onPressed: _busy ? null : () => _apply(specs),
      ),
      children: [
        for (final section in OptionSection.values)
          if (specs.any((spec) => spec.section == section)) ...[
            GSectionLabel(strings.t('advanced.section.${section.name}')),
            for (final spec in specs.where((spec) => spec.section == section))
              ..._option(strings, spec),
            const SizedBox(height: GTokens.space12),
          ],
      ],
    );
  }
}
