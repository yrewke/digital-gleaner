import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../basket.dart';
import '../components/g_bar.dart';
import '../components/g_button.dart';
import '../components/g_icon_button.dart';
import '../components/g_stages.dart';
import '../components/g_status_row.dart';
import '../components/g_thumb.dart';
import '../icon.dart';
import '../scope.dart';
import '../strings.dart';
import '../components/g_shortcut.dart';
import '../tokens.dart';

class QueueScreen extends StatefulWidget {
  const QueueScreen({super.key});

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  var _busy = false;
  ErrorCode? _error;

  Future<void> _act(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is GleanerError ? error.code : ErrorCode.unknown;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Object? _resultFor(QueueItem item, ReapHistory history) {
    if (item.status != QueueStatus.done) return null;
    if (item.reap case final reap?) return reap;
    final video = item.video;
    return history.entries
        .where(
          (entry) =>
              entry.videoSummary.id == video.id &&
              entry.videoSummary.platform == video.platform &&
              entry.savedPaths.isNotEmpty,
        )
        .firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final services = GleanerScope.of(context);
    final queue = services.queue;
    final strings = GStrings.of(context);
    return GActionShortcuts(
      onEscape: () => Navigator.of(context).maybePop(),
      autofocus: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(GTokens.space16),
                child: StreamBuilder<QueueSnapshot>(
                  stream: queue.changes,
                  builder: (context, snapshot) {
                    final state = snapshot.data ?? queue.current;
                    final done = state.counts[QueueStatus.done]!;
                    final reaps = [
                      for (final item in state.items)
                        if (item.status == QueueStatus.done &&
                            item.reap != null)
                          item.reap!,
                    ];
                    final count = state.items.length;
                    void openResults() =>
                        Navigator.of(context)
                            .pushNamed<void>('/result', arguments: reaps);
                    final pending =
                        state.counts[QueueStatus.waiting]! +
                        state.counts[QueueStatus.running]! +
                        state.counts[QueueStatus.paused]!;
                    final showLoop =
                        state.runningIndex != null ||
                        (pending > 0 &&
                            !state.isPaused &&
                            state.pausedUntil.isEmpty);
                    final error =
                        _error ??
                        (snapshot.hasError ? ErrorCode.unknown : null);
                    final header = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: GTokens.space10,
                      children: [
                        Row(
                          spacing: GTokens.space8,
                          children: [
                            GIconButton(
                              icon: 'chevron-left',
                              tooltip: strings.t('back'),
                              shortcut: strings.t('shortcut.escape'),
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                            Expanded(
                              child: Text(
                                strings.t('fq'),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            GIconButton(
                              icon: state.isPaused ? 'play' : 'pause',
                              tooltip: strings.t(
                                state.isPaused ? 'resumeQueue' : 'pauseQueue',
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => _act(
                                      state.isPaused
                                          ? queue.resume
                                          : queue.pause,
                                    ),
                            ),
                          ],
                        ),
                        GStatusRow(
                          leading: showLoop
                              ? const PixelBasketLoop()
                              : PixelBasket(level: done > 0 ? 3 : 0),
                          title:
                              '${strings.formatNumber(done)}/${strings.formatNumber(count)}'
                              ' · ${strings.t(state.isPaused ? 'queuePaused' : 'fqRun')}',
                          subtitle:
                              '${strings.formatNumber(pending)} ${strings.t('fqN')}',
                        ),
                        Text(
                          strings.t('queue.keepOpen'),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: GTokens.of(context).a1),
                        ),
                        if (error != null)
                          Semantics(
                            liveRegion: true,
                            child: Text(strings.error(error)),
                          ),
                      ],
                    );
                    return GActionShortcuts(
                      onEnter: reaps.length > 1 ? openResults : null,
                      onEscape: () => Navigator.of(context).maybePop(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: GTokens.space10,
                        children: [
                          Expanded(
                            child: CustomScrollView(
                              slivers: [
                                SliverToBoxAdapter(child: header),
                                if (count == 0)
                                  SliverToBoxAdapter(
                                    child: Text(strings.t('emptyQueue')),
                                  )
                                else
                                  SliverList.builder(
                                    itemCount: count,
                                    itemBuilder: (context, index) {
                                      final item = state.items[index];
                                      return _QueueRow(
                                        key: ValueKey(item.id),
                                        item: item,
                                        result: _resultFor(
                                          item,
                                          services.history,
                                        ),
                                        resumesAt:
                                            state.pausedUntil[item
                                                    .error
                                                    ?.platform ??
                                                item.video.platform],
                                        onRetry: _busy
                                            ? null
                                            : () => _act(
                                                () => queue.retry(item.id),
                                              ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                          if (reaps.length > 1)
                            GButton(
                              wide: true,
                              label: strings.withValue(
                                'queueResults',
                                reaps.length,
                              ),
                              shortcut: strings.t('shortcut.enter'),
                              onPressed: openResults,
                            ),
                          GButton(
                            ghost: true,
                            wide: true,
                            icon: 'trash',
                            label: strings.t('clearDone'),
                            onPressed: _busy || done == 0
                                ? null
                                : () => _act(queue.clearDone),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({
    super.key,
    required this.item,
    required this.resumesAt,
    required this.onRetry,
    required this.result,
  });

  final QueueItem item;
  final DateTime? resumesAt;
  final VoidCallback? onRetry;
  final Object? result;

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final type = Theme.of(context).textTheme;
    final muted = type.bodySmall?.copyWith(color: GTokens.of(context).a1);
    final video = item.video;
    final status = item.status;
    final progress = item.progress;
    final error = item.error?.code;
    final done = progress?.done;
    final total = progress?.total;
    final stage = strings.t(switch (progress?.stage) {
      ReapStage.info => 'st0',
      ReapStage.description => 'st1',
      ReapStage.transcript => 'st2',
      ReapStage.comments => 'st3',
      ReapStage.liveChat => 'chat',
      ReapStage.extras => 'stExtras',
      ReapStage.done || null => 'run',
    });
    final details = switch (status) {
      QueueStatus.waiting => strings.t('queued'),
      QueueStatus.running =>
        done == null
            ? stage
            : '$stage · ${strings.formatNumber(done)}'
                  '${total == null ? '' : '/${strings.formatNumber(total)}'}',
      QueueStatus.done => strings.t('done'),
      QueueStatus.failed =>
        error == null ? strings.t('fail') : strings.error(error),
      QueueStatus.paused =>
        error == ErrorCode.rateLimited && resumesAt != null
            ? strings.withValue(
                'queueResumesAt',
                _localTime(context, resumesAt!),
              )
            : error == null
            ? strings.t('queuePaused')
            : strings.error(error),
    };
    return InkWell(
      onTap: result == null
          ? null
          : () =>
                Navigator.of(context)
                    .pushNamed<void>('/result', arguments: result),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: GTokens.space8,
        ),
        child: Row(
          spacing: GTokens.space12,
          children: [
            GThumb(
              width: 96,
              height: 54,
              image: video.thumbnailUrl == null
                  ? null
                  : NetworkImage(video.thumbnailUrl!),
              duration: video.duration == null
                  ? null
                  : strings.formatDuration(video.duration!),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: GTokens.space4,
                children: [
                  Text(
                    GTokens.westernDigits(video.title),
                    textDirection: GStrings.contentDirection(
                      context,
                      video.title,
                    ),
                  ),
                  Row(
                    spacing: GTokens.space4,
                    children: [
                      if (status == QueueStatus.done)
                        const GIcon('check', size: 16),
                      if (status == QueueStatus.failed)
                        const GIcon('close', size: 16),
                      Expanded(child: Text(details, style: muted)),
                    ],
                  ),
                  if (status == QueueStatus.running) ...[
                    const GStages(stages: [GStage.run]),
                    if (done != null && total != null && total > 0)
                      GBar(fraction: done / total),
                  ],
                ],
              ),
            ),
            if (status == QueueStatus.failed)
              GButton(
                ghost: true,
                label: strings.t('retry'),
                onPressed: onRetry,
              ),
          ],
        ),
      ),
    );
  }

  String _localTime(BuildContext context, DateTime time) {
    final local = time.toLocal();
    final formats = MaterialLocalizations.of(context);
    final date = formats.formatCompactDate(local);
    final hour = formats.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return GTokens.westernDigits('$date $hour');
  }
}
