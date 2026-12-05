import 'package:flutter/material.dart';

import '../strings.dart';
import '../theme.dart';
import '../tokens.dart';
import 'g_button.dart';
import 'g_shortcut.dart';

class GTypeConfirm extends StatefulWidget {
  const GTypeConfirm({
    super.key,
    required this.word,
    required this.confirmLabel,
    required this.onConfirmed,
    this.onCancel,
    this.header,
  });

  final String word;
  final String confirmLabel;
  final VoidCallback onConfirmed;
  final VoidCallback? onCancel;
  final Widget? header;

  @override
  State<GTypeConfirm> createState() => _GTypeConfirmState();
}

class _GTypeConfirmState extends State<GTypeConfirm> {
  String _value = '';

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final colors = GTokens.of(context);
    final direction = Directionality.of(context);
    final expected = widget.word.characters.toList();
    final entered = _value.characters.toList();
    final confirm = _value == widget.word ? widget.onConfirmed : null;
    return GActionShortcuts(
      onEnter: confirm,
      onEscape: widget.onCancel,
      autofocus: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: GTokens.space12,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: GTokens.space12,
                children: [
                  ?widget.header,
                  Text(strings.withValue('confirm.prompt', widget.word)),
                  ExcludeSemantics(
                    child: Wrap(
                      spacing: GTokens.space6,
                      runSpacing: GTokens.space6,
                      children: [
                        for (final (index, letter) in expected.indexed)
                          _slot(
                            context,
                            index < entered.length ? entered[index] : '',
                            index < entered.length && entered[index] != letter,
                          ),
                      ],
                    ),
                  ),
                  TextField(
                    autofocus: widget.onCancel != null,
                    onChanged: (value) => setState(() => _value = value),
                    onSubmitted: (_) => confirm?.call(),
                    autocorrect: false,
                    enableSuggestions: false,
                    textDirection: direction,
                    decoration: InputDecoration(
                      labelText: strings.t('confirm.wordLabel'),
                      errorText:
                          entered.length > expected.length ||
                              entered.indexed.any(
                                (entry) =>
                                    entry.$1 < expected.length &&
                                    entry.$2 != expected[entry.$1],
                              )
                          ? strings.t('confirm.mismatch')
                          : null,
                      errorStyle: TextStyle(color: colors.ink),
                      errorBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: colors.a2),
                      ),
                      focusedErrorBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: colors.ink),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: GTokens.space8,
            runSpacing: GTokens.space4,
            children: [
              if (widget.onCancel != null)
                GButton(
                  label: strings.t('cancel'),
                  ghost: true,
                  shortcut: strings.t('shortcut.escape'),
                  onPressed: widget.onCancel,
                ),
              GButton(
                label: widget.confirmLabel,
                shortcut: strings.t('shortcut.enter'),
                onPressed: confirm,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _slot(BuildContext context, String letter, bool wrong) {
    final colors = GTokens.of(context);
    return Container(
      constraints: BoxConstraints(
        minWidth: MediaQuery.textScalerOf(context).scale(GTokens.slotWidth),
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: letter.isEmpty || wrong ? colors.a2 : colors.ink,
            width: GTokens.space3,
          ),
        ),
      ),
      child: Text(
        letter.isEmpty ? ' ' : letter,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: GleanerTheme.latin,
          fontFamilyFallback: const [GleanerTheme.arabicPixel],
          package: 'gleaner_ui',
          fontSize: 32,
          height: 1.2,
          color: wrong ? colors.a1 : colors.ink,
          decoration: wrong ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}
