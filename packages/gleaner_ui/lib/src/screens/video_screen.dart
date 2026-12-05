import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../basket.dart';
import '../components/g_bar.dart';
import '../components/g_button.dart';
import '../components/g_chip.dart';
import '../components/g_icon_button.dart';
import '../components/g_option_row.dart';
import '../components/g_section_label.dart';
import '../components/g_stages.dart';
import '../components/g_thumb.dart';
import '../icon.dart';
import '../scope.dart';
import '../strings.dart';
import '../components/g_shortcut.dart';
import '../tokens.dart';
import 'comment_preset_sheet.dart';

class VideoScreen extends StatelessWidget {
  const VideoScreen({super.key, required this.video});

  final VideoSummary video;

  @override
  Widget build(BuildContext context) => GActionShortcuts(
    onEscape: () => Navigator.of(context).maybePop(),
    autofocus: false,
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GIconButton(
                    icon: 'chevron-left',
                    tooltip: GStrings.of(context).t('back'),
                    shortcut: GStrings.of(context).t('shortcut.escape'),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsetsDirectional.all(GTokens.space16),
                    children: [VideoReapPanel(video: video)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class VideoPreview extends StatelessWidget {
  const VideoPreview({
    super.key,
    required this.video,
    required this.compact,
    this.loading = false,
  });

  final VideoSummary video;
  final bool compact;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final thumbnail = GThumb(
      image: video.thumbnailUrl == null
          ? null
          : NetworkImage(video.thumbnailUrl!),
      duration: video.duration == null
          ? null
          : strings.formatDuration(video.duration!),
    );
    final type = Theme.of(context).textTheme;
    final metadata = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: GTokens.space4,
      children: [
        if (loading && video.title.isEmpty)
          FractionallySizedBox(
            widthFactor: .75,
            child: ColoredBox(
              color: GTokens.of(context).a3,
              child: const SizedBox(height: GTokens.space10),
            ),
          )
        else
          Text(
            GTokens.westernDigits(video.title),
            textDirection: GStrings.contentDirection(context, video.title),
            style: type.titleLarge,
          ),
        if (video.channel != null || video.viewCount != null)
          Text(
            [
              if (video.channel != null) GTokens.westernDigits(video.channel!),
              if (video.viewCount case final views?)
                '${strings.formatNumber(views)} ${strings.t('views')}',
            ].join(' · '),
            style: type.bodySmall?.copyWith(color: GTokens.of(context).a1),
          ),
      ],
    );
    if (compact) {
      return Row(
        spacing: GTokens.space12,
        children: [
          thumbnail,
          Expanded(child: metadata),
          if (loading)
            Semantics(
              label: strings.t('probing'),
              liveRegion: true,
              child: const PixelBasketLoop(),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: GTokens.space12,
      children: [
        AspectRatio(aspectRatio: 16 / 9, child: thumbnail),
        metadata,
      ],
    );
  }
}

/// Shared options and queue progress for the page and the share sheet.
class VideoReapPanel extends StatefulWidget {
  const VideoReapPanel({super.key, required this.video, this.compact = false});

  final VideoSummary video;
  final bool compact;

  @override
  State<VideoReapPanel> createState() => _VideoReapPanelState();
}

class _VideoReapPanelState extends State<VideoReapPanel> {
  late ReapSettings _settings;
  ReapQueue? _queue;
  StreamSubscription<QueueSnapshot>? _subscription;
  String? _itemId;
  QueueItem? _item;
  final _finished = <ReapStage>{};
  ReapProgress? _comments;
  ErrorCode? _error;
  var _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = GleanerScope.of(context);
    if (_queue == null) _settings = services.settings.current.defaultReap;
    if (identical(_queue, services.queue)) return;
    unawaited(_subscription?.cancel());
    _queue = services.queue;
    _subscription = services.queue.changes.listen(
      _update,
      onError: (Object error) {
        if (mounted && _itemId != null) {
          setState(() => _error = ErrorCode.unknown);
        }
      },
    );
  }

  void _update(QueueSnapshot snapshot) {
    final id = _itemId;
    if (id == null) return;
    final item = snapshot.items.where((item) => item.id == id).firstOrNull;
    if (identical(item, _item)) return;
    setState(() {
      final current = item?.progress;
      final previous = _item?.progress?.stage;
      if (item?.status == QueueStatus.running && current == null) {
        _finished.clear();
        _comments = null;
      } else if (previous != null &&
          current != null &&
          previous != current.stage) {
        _finished.add(previous);
      }
      if (current?.stage == ReapStage.comments) _comments = current;
      _item = item;
      if (item == null) _itemId = null;
    });
  }

  Future<void> _run() async {
    if (_busy) return;
    final queue = _queue!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final item = _item;
      if (item == null) {
        _itemId = await queue.add(widget.video, _settings);
      } else if (item.error?.code == ErrorCode.engineBroken) {
        await queue.resume();
      } else {
        await queue.retry(item.id);
      }
      if (mounted) _update(queue.current);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is GleanerError ? error.code : ErrorCode.unknown,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choosePreset() async {
    final settings = await CommentPresetSheet.show(context, _settings);
    if (mounted && settings != null) setState(() => _settings = settings);
  }

  Future<void> _advanced() async {
    final advanced = await Navigator.of(context).pushNamed<Map<String, Object>>(
      '/advanced',
      arguments: (
        platform: widget.video.platform,
        advanced: _settings.advanced,
      ),
    );
    if (!mounted || advanced == null) return;
    setState(
      () => _settings = ReapSettings(
        preset: _settings.preset,
        customLimits: _settings.customLimits,
        transcriptLangs: _settings.transcriptLangs,
        advanced: advanced,
      ),
    );
  }

  bool _enabled(List<OptionSpec> specs, String id) {
    final spec = specs.where((option) => option.id == id).firstOrNull;
    if (spec?.platforms case final platforms?) {
      if (!platforms.contains(widget.video.platform)) return false;
    }
    return (_settings.advanced[id] ?? spec?.defaultValue) == true;
  }

  Widget _progress(BuildContext context, QueueItem item) {
    final strings = GStrings.of(context);
    final options = GleanerScope.of(context).engine.options;
    final stages = {
      ReapStage.info: 'st0',
      ReapStage.description: 'st1',
      if (_settings.transcriptLangs.isNotEmpty) ReapStage.transcript: 'st2',
      if (!_settings.limits.isNone) ReapStage.comments: 'st3',
      if (_enabled(options, 'live_chat')) ReapStage.liveChat: 'chat',
      if (_enabled(options, 'sponsorblock')) ReapStage.extras: 'stExtras',
    };
    final current = item.progress?.stage;
    final complete =
        current == ReapStage.done || item.status == QueueStatus.done;
    final states = {
      for (final stage in stages.keys)
        stage: complete
            ? GStage.on
            : current == stage
            ? GStage.run
            : _finished.contains(stage)
            ? GStage.on
            : GStage.off,
    };
    final count = _comments?.done;
    final total = _comments?.total;
    final fraction =
        states.values.where((state) => state == GStage.on).length /
        states.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: GTokens.space12,
      children: [
        Row(
          spacing: GTokens.space14,
          children: [
            PixelBasketProgress(
              fraction: fraction,
              pixelSize: widget.compact ? 4 : 3,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (item.status == QueueStatus.waiting)
                    GSectionLabel(strings.t('queued')),
                  for (final MapEntry(key: stage, value: label)
                      in stages.entries)
                    Row(
                      spacing: GTokens.space6,
                      children: [
                        SizedBox.square(
                          dimension: GTokens.space16,
                          child: switch (states[stage]!) {
                            GStage.on => const GIcon('check', size: 16),
                            GStage.run => const PixelBasketLoop(pixelSize: 1),
                            GStage.off => null,
                          },
                        ),
                        Expanded(child: Text(strings.t(label))),
                        if (stage == ReapStage.comments && count != null)
                          Flexible(
                            child: Text(
                              total == null
                                  ? strings.formatNumber(count)
                                  : '${strings.formatNumber(count)}/${strings.formatNumber(total)}',
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        GStages(stages: states.values.toList()),
        ExcludeSemantics(child: GBar(fraction: fraction)),
        if (item.status == QueueStatus.waiting ||
            item.status == QueueStatus.running)
          Text(
            strings.t('queue.keepOpen'),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: GTokens.of(context).a1),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final item = _item;
    final result = item?.reap;
    if (result != null && ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pushReplacementNamed<void, void>(
            '/result',
            arguments: (freshReap: result),
          );
        }
      });
    }
    final error = _error ?? item?.error?.code;
    final canRetry =
        item == null ||
        item.status == QueueStatus.failed ||
        error == ErrorCode.cancelled ||
        error == ErrorCode.engineBroken;
    return GActionShortcuts(
      onEnter: !_busy && (item == null || canRetry) ? _run : null,
      onEscape: () => Navigator.of(context).maybePop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: GTokens.space14,
        children: [
          VideoPreview(video: widget.video, compact: widget.compact),
          if (item != null)
            _progress(context, item)
          else ...[
            GOptionRow(
              icon: 'file-text',
              label: strings.t('text'),
              hint: strings.t('textS'),
              trailing: GIconButton(
                icon: 'sliders',
                tooltip: strings.t('cpT'),
                onPressed: _busy ? null : _choosePreset,
              ),
            ),
            Wrap(
              spacing: GTokens.space6,
              runSpacing: GTokens.space4,
              children: [
                for (final preset in CommentPreset.values)
                  if (preset != CommentPreset.custom ||
                      _settings.preset == preset)
                    GChip(
                      label: strings.commentPreset(preset),
                      pressed: _settings.preset == preset,
                      choice: true,
                      icon: preset == CommentPreset.none
                          ? null
                          : 'comment-text',
                      onPressed: _busy
                          ? null
                          : preset == CommentPreset.custom
                          ? _choosePreset
                          : () => setState(
                              () => _settings = ReapSettings(
                                preset: preset,
                                transcriptLangs: _settings.transcriptLangs,
                                advanced: _settings.advanced,
                              ),
                            ),
                    ),
              ],
            ),
            InkWell(
              onTap: _busy ? null : _advanced,
              child: GOptionRow(
                icon: 'sliders',
                label: strings.t('advRow'),
                trailing: const GIcon('chevron-right', size: 16),
              ),
            ),
          ],
          if (error != null)
            Semantics(liveRegion: true, child: Text(strings.error(error))),
          if (item == null || canRetry)
            GButton(
              label: strings.t(error == null ? 'reap' : 'retry'),
              shortcut: strings.t('shortcut.enter'),
              icon: error == null ? 'download' : 'refresh',
              onPressed: _busy ? null : _run,
              wide: true,
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
