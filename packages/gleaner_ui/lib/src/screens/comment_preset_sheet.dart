import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../components/g_button.dart';
import '../components/g_input_field.dart';
import '../components/g_option_row.dart';
import '../components/g_sheet.dart';
import '../icon.dart';
import '../strings.dart';
import '../components/g_shortcut.dart';
import '../tokens.dart';

class CommentPresetSheet extends StatefulWidget {
  const CommentPresetSheet({super.key, required this.settings});

  final ReapSettings settings;

  static Future<ReapSettings?> show(
    BuildContext context,
    ReapSettings settings,
  ) => showModalBottomSheet<ReapSettings>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (_) => CommentPresetSheet(settings: settings),
  );

  @override
  State<CommentPresetSheet> createState() => _CommentPresetSheetState();
}

class _CommentPresetSheetState extends State<CommentPresetSheet> {
  late final _top = TextEditingController(
    text: widget.settings.customLimits?.top?.toString(),
  );
  late final _replies = TextEditingController(
    text: widget.settings.customLimits?.repliesPer?.toString(),
  );
  late var _custom = widget.settings.preset == CommentPreset.custom;
  var _invalid = false;

  void _choose(CommentPreset preset, [CommentLimits? limits]) {
    Navigator.of(context).pop(
      ReapSettings(
        preset: preset,
        customLimits: limits,
        transcriptLangs: widget.settings.transcriptLangs,
        advanced: widget.settings.advanced,
      ),
    );
  }

  void _applyCustom() {
    final top = int.tryParse(_top.text);
    final replies = int.tryParse(_replies.text);
    if ((_top.text.isNotEmpty && top == null) ||
        (_replies.text.isNotEmpty && replies == null)) {
      setState(() => _invalid = true);
      return;
    }
    _choose(CommentPreset.custom, CommentLimits(top: top, repliesPer: replies));
  }

  @override
  void dispose() {
    _top.dispose();
    _replies.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    String limit(int? value) =>
        value == null ? strings.t('all') : strings.formatNumber(value);
    return GActionShortcuts(
      onEnter: _custom ? _applyCustom : null,
      onEscape: () => Navigator.of(context).maybePop(),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: GSheet(
              label: strings.t('cpT'),
              children: [
                Text(
                  strings.t('cpT'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Column(
                  children: [
                    for (final preset in CommentPreset.values)
                      InkWell(
                        onTap: preset == CommentPreset.custom
                            ? () => setState(() => _custom = !_custom)
                            : () => _choose(preset),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: GTokens.touchTarget.height,
                          ),
                          child: GOptionRow(
                            selected: _custom
                                ? preset == CommentPreset.custom
                                : preset == widget.settings.preset,
                            label: strings.commentPreset(preset),
                            hint: preset.limits == null
                                ? null
                                : '${strings.t('top')} ${limit(preset.limits!.top)}'
                                      ' · ${strings.t('rep')} ${limit(preset.limits!.repliesPer)}',
                            trailing: preset == CommentPreset.custom
                                ? GIcon(
                                    _custom ? 'check' : 'chevron-right',
                                    size: 16,
                                  )
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
                if (_custom) ...[
                  GInputField(
                    label: strings.t('topComments'),
                    hint: strings.t('all'),
                    controller: _top,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      _westernDigits,
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                  GInputField(
                    label: strings.t('rep'),
                    hint: strings.t('all'),
                    controller: _replies,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      _westernDigits,
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    onSubmitted: (_) => _applyCustom(),
                  ),
                  if (_invalid)
                    Semantics(
                      liveRegion: true,
                      child: Text(strings.t('invalidLimit')),
                    ),
                  GButton(
                    label: strings.t('apply'),
                    shortcut: strings.t('shortcut.enter'),
                    onPressed: _applyCustom,
                    wide: true,
                  ),
                ],
                GButton(
                  label: strings.t('cancel'),
                  shortcut: strings.t('shortcut.escape'),
                  ghost: true,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final _westernDigits = TextInputFormatter.withFunction(
  (_, value) => value.copyWith(text: GTokens.westernDigits(value.text)),
);
