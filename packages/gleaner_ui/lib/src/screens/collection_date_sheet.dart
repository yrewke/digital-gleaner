import 'package:flutter/material.dart';

import '../components/g_button.dart';
import '../components/g_sheet.dart';
import '../components/g_shortcut.dart';
import '../strings.dart';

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
    builder: (context) =>
        SingleChildScrollView(child: CollectionDateSheet(date: date)),
  );

  @override
  State<CollectionDateSheet> createState() => _CollectionDateSheetState();
}

class _CollectionDateSheetState extends State<CollectionDateSheet> {
  late final _today = DateUtils.dateOnly(DateTime.now());
  late final _initialDate = DateUtils.dateOnly(widget.date ?? _today);
  late var _date = _initialDate;

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    void apply() =>
        Navigator.of(context)
            .pop((date: DateTime.utc(_date.year, _date.month, _date.day)));
    return GActionShortcuts(
      onEnter: apply,
      onEscape: () => Navigator.of(context).maybePop(),
      child: GSheet(
        children: [
          Text(strings.t('sinceDate')),
          CalendarDatePicker(
            initialDate: _initialDate,
            firstDate: DateTime(1900),
            lastDate: _today,
            onDateChanged: (date) => _date = date,
          ),
          GButton(
            label: strings.t('apply'),
            shortcut: strings.t('shortcut.enter'),
            onPressed: apply,
          ),
          if (widget.date != null)
            GButton(
              ghost: true,
              label: strings.t('clearDate'),
              onPressed: () => Navigator.of(context).pop((date: null)),
            ),
          GButton(
            label: strings.t('cancel'),
            shortcut: strings.t('shortcut.escape'),
            ghost: true,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
