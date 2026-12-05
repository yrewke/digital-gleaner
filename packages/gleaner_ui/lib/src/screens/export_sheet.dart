import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../basket.dart';
import '../components/g_sheet.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../components/g_button.dart';
import '../components/g_corner_ticks.dart';
import '../icon.dart';
import '../components/g_selection_cursor.dart';
import '../components/g_shortcut.dart';
import '../components/g_stepped_border.dart';
import '../tokens.dart';

class ExportSheet extends StatefulWidget {
  const ExportSheet({super.key, required this.pack});

  final Pack pack;

  static Future<void> show(BuildContext context, Pack pack) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        backgroundColor: Colors.transparent,
        barrierColor: GTokens.of(context).bg.withValues(alpha: .55),
        builder: (_) => ExportSheet(pack: pack),
      );

  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

typedef _ExportData = ({Map<ExportFormat, List<int>> bytes, String markdown});

class _ExportSheetState extends State<ExportSheet> {
  static const _exporter = GleanerPackExporter();
  late final Future<_ExportData> _exports;
  var _busy = false;
  ExportFormat? _selected = ExportFormat.json;
  String? _path;
  String? _messageKey;

  @override
  void initState() {
    super.initState();
    _exports = _buildExports(widget.pack);
  }

  // Keep the isolate closure outside the widget state so it captures only pack.
  static Future<_ExportData> _buildExports(Pack pack) =>
      Isolate.run<_ExportData>(() {
        final markdown = _exporter.toMarkdown(pack);
        return (
          bytes: {
            ExportFormat.json: utf8.encode(_exporter.toJson(pack)),
            ExportFormat.markdown: utf8.encode(markdown),
            ExportFormat.csv: _exporter.toCsv(pack),
          },
          markdown: markdown,
        );
      });

  Future<void> _export(ExportFormat? format, _ExportData data) async {
    if (_busy) return;
    final services = GleanerScope.of(context);
    setState(() {
      _busy = true;
      _selected = format;
      _path = null;
      _messageKey = null;
    });
    String? path;
    String? messageKey;
    try {
      if (format == null) {
        await services.exportSink.copyText(data.markdown);
        messageKey = 'export.copied';
      } else {
        path = await services.exportSink.save(
          _exporter.fileName(widget.pack, format),
          data.bytes[format]!,
        );
        for (final reap in widget.pack.reaps) {
          await services.history.add(
            HistoryEntry(reap.video, reap.reapedAt, [path]),
          );
        }
      }
    } catch (_) {
      messageKey = path == null ? 'export.failed' : 'export.historyFailed';
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _path = path;
          _messageKey = messageKey;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<_ExportData>(future: _exports, builder: _buildSheet);

  Widget _buildSheet(
    BuildContext context,
    AsyncSnapshot<_ExportData> snapshot,
  ) {
    final data = snapshot.data;
    final messageKey = snapshot.hasError ? 'export.failed' : _messageKey;
    final strings = GStrings.of(context);
    final type = Theme.of(context).textTheme;
    final colors = GTokens.of(context);
    final muted = type.bodySmall?.copyWith(color: colors.a1);

    Widget tile(String label, String hint, ExportFormat? format) {
      final selected = format == _selected;
      final size = data?.bytes[format ?? ExportFormat.markdown]?.length;
      return Expanded(
        child: Semantics(
          selected: selected,
          child: TextButton(
            onPressed: _busy || data == null
                ? null
                : () => _export(format, data),
            style: TextButton.styleFrom(
              alignment: AlignmentDirectional.topStart,
              foregroundColor: selected ? colors.ink : colors.a1,
              disabledForegroundColor: selected ? colors.ink : colors.a1,
              minimumSize: GTokens.touchTarget,
              padding: const EdgeInsetsDirectional.all(GTokens.space12),
              shape: const GSteppedBorder(),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: GTokens.space4,
              children: [
                Row(
                  spacing: GTokens.space6,
                  children: [
                    GSelectionCursor(selected: selected),
                    if (format == null) const GIcon('copy', size: 16),
                    Flexible(
                      child: Text(
                        strings.t(label),
                        style: format == null
                            ? null
                            : const TextStyle(
                                fontFamily: GleanerTheme.latin,
                                package: 'gleaner_ui',
                                fontSize: 16,
                              ),
                      ),
                    ),
                    if (selected && gHasDesktopShortcuts(context))
                      GShortcutHint(strings.t('shortcut.enter')),
                  ],
                ),
                Text(strings.t(hint), style: muted),
                if (size != null)
                  Text(
                    strings.withValue(
                      'export.bytes',
                      strings.groupedCount(size),
                    ),
                    style: muted,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    Widget row(List<Widget> children) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: GTokens.space10,
        children: children,
      ),
    );

    return GActionShortcuts(
      onEnter: _busy || data == null ? null : () => _export(_selected, data),
      onEscape: () => Navigator.of(context).maybePop(),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: GSheet(
            label: strings.t('expT'),
            children: [
              Semantics(
                header: true,
                child: Text(strings.t('expT'), style: type.headlineSmall),
              ),
              if (snapshot.connectionState == ConnectionState.waiting)
                Center(
                  child: Semantics(
                    container: true,
                    label: strings.t('export.preparing'),
                    liveRegion: true,
                    child: const PixelBasketLoop(),
                  ),
                ),
              GCornerTicks(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    row([
                      tile('export.json', 'jsonS', ExportFormat.json),
                      tile('export.md', 'mdS', ExportFormat.markdown),
                    ]),
                    row([
                      tile('export.csv', 'csvS', ExportFormat.csv),
                      tile('export.copy', 'copyS', null),
                    ]),
                  ],
                ),
              ),
              GButton(
                label: strings.t('cancel'),
                shortcut: strings.t('shortcut.escape'),
                ghost: true,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              if (_path case final path?)
                Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.t('export.saved'), style: muted),
                      SelectableText(path, textDirection: TextDirection.ltr),
                    ],
                  ),
                ),
              if (messageKey != null)
                Semantics(liveRegion: true, child: Text(strings.t(messageKey))),
            ],
          ),
        ),
      ),
    );
  }
}
