import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../components/g_sheet.dart';
import '../icon.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../tokens.dart';

class ExportSheet extends StatefulWidget {
  const ExportSheet({super.key, required this.pack});

  final Pack pack;

  static Future<void> show(BuildContext context, Pack pack) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        barrierColor: GTokens.of(context).bg.withValues(alpha: .55),
        builder: (_) => ExportSheet(pack: pack),
      );

  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  static const _exporter = GleanerPackExporter();
  late final _markdown = _exporter.toMarkdown(widget.pack);
  late final _bytes = {
    ExportFormat.json: utf8.encode(_exporter.toJson(widget.pack)),
    ExportFormat.markdown: utf8.encode(_markdown),
    ExportFormat.csv: _exporter.toCsv(widget.pack),
  };
  var _busy = false;
  String? _path;
  String? _messageKey;

  Future<void> _export(ExportFormat? format) async {
    if (_busy) return;
    final services = GleanerScope.of(context);
    setState(() {
      _busy = true;
      _path = null;
      _messageKey = null;
    });
    String? path;
    String? messageKey;
    try {
      if (format == null) {
        await services.exportSink.copyText(_markdown);
        messageKey = 'export.copied';
      } else {
        path = await services.exportSink.save(
          _exporter.fileName(widget.pack, format),
          _bytes[format]!,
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
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final type = Theme.of(context).textTheme;
    final colors = GTokens.of(context);
    final muted = type.bodySmall?.copyWith(color: colors.a1);

    Widget tile(String label, String hint, ExportFormat? format) {
      final size = _bytes[format ?? ExportFormat.markdown]!.length;
      return Expanded(
        child: TextButton(
          onPressed: _busy ? null : () => _export(format),
          style: TextButton.styleFrom(
            alignment: AlignmentDirectional.topStart,
            foregroundColor: colors.ink,
            minimumSize: GTokens.touchTarget,
            padding: const EdgeInsets.all(GTokens.space12),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(GTokens.radius12),
            ),
            side: BorderSide(color: colors.a2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: GTokens.space4,
            children: [
              if (format == null)
                Row(
                  spacing: GTokens.space8,
                  children: [
                    const GIcon('copy', size: 16),
                    Flexible(child: Text(strings.t(label))),
                  ],
                )
              else
                Text(
                  strings.t(label),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontFamily: GleanerTheme.latin,
                    package: 'gleaner_ui',
                    fontSize: 16,
                  ),
                ),
              Text(strings.t(hint), style: muted),
              Text(
                strings.withValue('export.bytes', strings.groupedCount(size)),
                style: muted,
              ),
            ],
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

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: GSheet(
          children: [
            Semantics(
              header: true,
              child: Text(strings.t('expT'), style: type.headlineSmall),
            ),
            row([
              tile('export.json', 'jsonS', ExportFormat.json),
              tile('export.md', 'mdS', ExportFormat.markdown),
            ]),
            row([
              tile('export.csv', 'csvS', ExportFormat.csv),
              tile('export.copy', 'copyS', null),
            ]),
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
            if (_messageKey case final key?)
              Semantics(liveRegion: true, child: Text(strings.t(key))),
          ],
        ),
      ),
    );
  }
}
