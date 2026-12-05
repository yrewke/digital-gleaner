import 'package:flutter/material.dart';

import '../components/g_button.dart';
import '../components/g_sheet.dart';
import '../components/g_shortcut.dart';
import '../strings.dart';
import '../tokens.dart';

class CollectionDateSheet extends StatefulWidget {
  const CollectionDateSheet({super.key, required this.date});

  final DateTime? date;

  static Future<({DateTime? date})?> show(
    BuildContext context,
    DateTime? date,
  ) => showModalBottomSheet<({DateTime? date})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (context) => Padding(
      padding: EdgeInsetsDirectional.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: CollectionDateSheet(date: date),
    ),
  );

  @override
  State<CollectionDateSheet> createState() => _CollectionDateSheetState();
}

class _CollectionDateSheetState extends State<CollectionDateSheet> {
  final _form = GlobalKey<FormState>();
  late final _today = DateUtils.dateOnly(DateTime.now());
  late var _date = DateUtils.dateOnly(widget.date ?? _today);

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Material 3 gives the month grid 12 px of padding on each side.
        final calendarFits =
            constraints.maxWidth >=
                DateTime.daysPerWeek * GTokens.touchTarget.width + 24 &&
            Theme.of(context).useMaterial3 &&
            MediaQuery.orientationOf(context) == Orientation.portrait;
        final firstDate = DateTime(1900);
        void apply() {
          if (!calendarFits) {
            final form = _form.currentState!;
            if (!form.validate()) return;
            form.save();
          }
          Navigator.of(context)
              .pop((date: DateTime.utc(_date.year, _date.month, _date.day)));
        }

        return GActionShortcuts(
          onEnter: apply,
          onEscape: () => Navigator.of(context).maybePop(),
          child: SingleChildScrollView(
            child: GSheet(
              label: strings.t('sinceDate'),
              horizontalPadding: 0,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: GTokens.space16,
                  ),
                  child: Text(strings.t('sinceDate')),
                ),
                if (calendarFits)
                  CalendarDatePicker(
                    initialDate: _date,
                    firstDate: firstDate,
                    lastDate: _today,
                    onDateChanged: (date) => _date = date,
                  )
                else
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: GTokens.space16,
                    ),
                    child: Form(
                      key: _form,
                      child: InputDatePickerFormField(
                        initialDate: _date,
                        firstDate: firstDate,
                        lastDate: _today,
                        onDateSaved: (date) => _date = date,
                        onDateSubmitted: (date) => apply(),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: GTokens.space16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: GTokens.space14,
                    children: [
                      GButton(
                        label: strings.t('apply'),
                        shortcut: strings.t('shortcut.enter'),
                        onPressed: apply,
                      ),
                      if (widget.date != null)
                        GButton(
                          ghost: true,
                          label: strings.t('clearDate'),
                          onPressed: () =>
                              Navigator.of(context).pop((date: null)),
                        ),
                      GButton(
                        label: strings.t('cancel'),
                        shortcut: strings.t('shortcut.escape'),
                        ghost: true,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
