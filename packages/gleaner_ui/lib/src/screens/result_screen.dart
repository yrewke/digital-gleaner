import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../components/g_button.dart';
import '../components/g_chip.dart';
import '../components/g_icon_button.dart';
import '../components/g_option_row.dart';
import '../components/g_section_label.dart';
import '../components/g_tabs.dart';
import '../components/g_thumb.dart';
import '../strings.dart';
import '../theme.dart';
import '../components/g_achievement_banner.dart';
import '../components/g_badge.dart';
import '../components/g_corner_ticks.dart';
import '../components/g_shortcut.dart';
import '../components/g_typewriter.dart';
import '../tokens.dart';
import 'export_sheet.dart';

class ResultScreen extends StatefulWidget {
  ResultScreen({
    super.key,
    required List<Reap> reaps,
    required this.appVersion,
    this.fresh = false,
  }) : assert(reaps.isNotEmpty),
       reaps = List.unmodifiable(reaps),
       historyEntry = null;

  const ResultScreen.history(HistoryEntry entry, {super.key})
    : historyEntry = entry,
      reaps = const [],
      appVersion = '',
      fresh = false;

  final List<Reap> reaps;
  final String appVersion;
  final bool fresh;
  final HistoryEntry? historyEntry;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  var _video = 0;
  var _tab = 0;
  var _language = 0;

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final entry = widget.historyEntry;
    final reap = entry == null ? widget.reaps[_video] : null;
    final video = reap?.video ?? entry!.videoSummary;
    final comments = reap == null ? null : _thread(reap.comments).length;
    void export() => ExportSheet.show(
      context,
      Pack(
        created: DateTime.now().toUtc(),
        appVersion: widget.appVersion,
        reaps: widget.reaps,
      ),
    );
    return GActionShortcuts(
      onEscape: () => Navigator.of(context).maybePop(),
      onEnter: reap == null ? null : export,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(GTokens.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: GTokens.space14,
                  children: [
                    Row(
                      spacing: GTokens.space12,
                      children: [
                        GIconButton(
                          icon: 'chevron-left',
                          tooltip: strings.t('back'),
                          shortcut: strings.t('shortcut.escape'),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        Expanded(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: MediaQuery.sizeOf(context).height / 4,
                            ),
                            child: SingleChildScrollView(
                              primary: false,
                              child: Semantics(
                                header: true,
                                child: widget.fresh
                                    ? GTypewriter(
                                        video.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      )
                                    : Text(
                                        GTokens.westernDigits(video.title),
                                        textDirection:
                                            GStrings.contentDirection(
                                              context,
                                              video.title,
                                            ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (widget.reaps.length > 1)
                      _choices(
                        widget.reaps.length,
                        _video,
                        (index) =>
                            strings.withValue('resultPosition', index + 1),
                        (index) => setState(() {
                          _video = index;
                          _language = 0;
                        }),
                      ),
                    if (reap != null)
                      GTabs(
                        labels: [
                          strings.t('over'),
                          strings.t('trans'),
                          strings.t('cmts'),
                          strings.t('chap'),
                        ],
                        counts: [
                          null,
                          reap.transcripts.length,
                          comments,
                          reap.chapters.length,
                        ],
                        selectedIndex: _tab,
                        onChanged: (index) => setState(() => _tab = index),
                      ),
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          KeyedSubtree(
                            key: ValueKey((_video, _tab)),
                            child: switch (_tab) {
                              1 => _transcript(context, reap!),
                              2 => _ResultComments(reap: reap!),
                              3 => ListView(
                                children: [
                                  for (final chapter in reap!.chapters)
                                    _TimedLine(
                                      time: chapter.start,
                                      text: chapter.title,
                                    ),
                                ],
                              ),
                              _ => _overview(context, video, reap, entry),
                            },
                          ),
                          if (widget.fresh && comments != null)
                            Align(
                              alignment: AlignmentDirectional.bottomCenter,
                              child: GAchievementBanner(
                                title: strings.t('achievement.reap'),
                                label: strings.t('cmts'),
                                count: comments,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (reap != null)
                      GButton(
                        label: strings.t('export'),
                        shortcut: strings.t('shortcut.enter'),
                        icon: 'upload',
                        wide: true,
                        onPressed: export,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overview(
    BuildContext context,
    VideoSummary video,
    Reap? reap,
    HistoryEntry? entry,
  ) {
    final strings = GStrings.of(context);
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: GTokens.of(context).a1);
    Widget stat(String key, String value) => GOptionRow(
      label: strings.t(key),
      trailing: Text(value, textDirection: TextDirection.ltr),
    );

    return ListView(
      children: [
        Row(
          spacing: GTokens.space12,
          children: [
            GThumb(
              width: 128,
              height: 72,
              image: video.thumbnailUrl == null
                  ? null
                  : NetworkImage(video.thumbnailUrl!),
              duration: video.duration == null
                  ? null
                  : strings.formatDuration(video.duration!),
            ),
            if (video.channel case final channel?)
              Expanded(
                child: Text(
                  GTokens.westernDigits(channel),
                  textDirection: GStrings.contentDirection(context, channel),
                  style: muted,
                ),
              ),
          ],
        ),
        if (video.viewCount != null || video.likeCount != null)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: GTokens.space8,
            ),
            child: Wrap(
              spacing: GTokens.space8,
              runSpacing: GTokens.space4,
              children: [
                if (video.viewCount case final views?)
                  GBadge(icon: 'play', label: strings.t('views'), count: views),
                if (video.likeCount case final likes?)
                  GBadge(
                    icon: 'check',
                    label: strings.t('likes'),
                    count: likes,
                  ),
              ],
            ),
          ),
        if (video.uploadDate case final date?) stat('uploadDate', _date(date)),
        if (reap?.description case final description?
            when description.isNotEmpty) ...[
          GSectionLabel(strings.t('description')),
          SelectableText(
            GTokens.westernDigits(description),
            textDirection: GStrings.contentDirection(context, description),
          ),
        ],
        if (reap != null && reap.chapters.isNotEmpty) ...[
          GSectionLabel(strings.t('chap')),
          for (final chapter in reap.chapters)
            _TimedLine(time: chapter.start, text: chapter.title),
        ],
        if (reap != null)
          for (final warning in reap.warnings)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: GTokens.space8),
              child: Text(strings.t('warn.${warning.code.name}'), style: muted),
            ),
        if (entry != null) ...[
          GSectionLabel(strings.t('resultUnavailable')),
          for (final path in entry.savedPaths)
            SelectableText(path, textDirection: TextDirection.ltr),
        ],
      ],
    );
  }

  Widget _transcript(BuildContext context, Reap reap) {
    final strings = GStrings.of(context);
    final transcripts = reap.transcripts;
    if (transcripts.isEmpty) {
      return Align(
        alignment: AlignmentDirectional.topStart,
        child: Text(strings.t('warn.noTranscript')),
      );
    }
    final cues = transcripts[_language].cues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: GTokens.space8,
      children: [
        if (transcripts.length > 1)
          _choices(transcripts.length, _language, (index) {
            final transcript = transcripts[index];
            final base = transcript.lang.split('-').first.toLowerCase();
            return transcript.name ??
                switch (base) {
                  'ar' || 'en' when base == transcript.lang => strings.t(
                    'language.$base',
                  ),
                  _ => transcript.lang,
                };
          }, (index) => setState(() => _language = index)),
        Expanded(
          child: cues.isEmpty
              ? Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Text(strings.t('warn.noTranscript')),
                )
              : ListView.builder(
                  key: ValueKey(_language),
                  itemCount: cues.length,
                  itemBuilder: (context, index) {
                    final cue = cues[index];
                    return _TimedLine(time: cue.start, text: cue.text);
                  },
                ),
        ),
      ],
    );
  }

  Widget _choices(
    int count,
    int selected,
    String Function(int) label,
    ValueChanged<int> onChanged,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      spacing: GTokens.space8,
      children: [
        for (var index = 0; index < count; index++)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: GChip(
              label: label(index),
              pressed: selected == index,
              choice: true,
              onPressed: () => onChanged(index),
            ),
          ),
      ],
    ),
  );
}

class _TimedLine extends StatelessWidget {
  const _TimedLine({required this.time, required this.text});

  final Duration time;
  final String text;

  @override
  Widget build(BuildContext context) {
    final direction = GStrings.contentDirection(context, text);
    String pad(int number) => number.toString().padLeft(2, '0');
    final stamp =
        '${pad(time.inHours)}:${pad(time.inMinutes % 60)}:'
        '${pad(time.inSeconds % 60)}';
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: GTokens.space6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: GTokens.space10,
        children: [
          Text(
            stamp,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontFamily: GleanerTheme.latin,
              package: 'gleaner_ui',
              fontSize: 16,
              color: GTokens.of(context).a1,
            ),
          ),
          Expanded(
            child: Text(
              GTokens.westernDigits(text),
              textAlign: TextAlign.start,
              textDirection: direction,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultComments extends StatelessWidget {
  const _ResultComments({required this.reap});

  final Reap reap;

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final colors = GTokens.of(context);
    final type = Theme.of(context).textTheme;
    final muted = type.bodySmall?.copyWith(color: colors.a1);
    final rows = _thread(reap.comments).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: GTokens.space8,
      children: [
        GSectionLabel(
          strings.commentCount(rows.length, reap.video.commentCount),
        ),
        // Without this, a thread that could not be read looks like no comments.
        if (reap.warnings.any((w) => w.code == WarningCode.partialComments))
          Text(strings.t('warn.partialComments'), style: muted),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final (comment, depth) = rows[index];
              final metadata = [
                if (comment.author case final author?)
                  GTokens.westernDigits(author),
                if (comment.likes case final likes?)
                  '${strings.groupedCount(likes)} ${strings.t('likes')}',
                if (comment.timestamp case final date?) _date(date),
              ];
              return Padding(
                padding: EdgeInsetsDirectional.only(
                  start: GTokens.space20 * depth,
                  bottom: GTokens.space6,
                ),
                child: GCornerTicks(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: GTokens.space6,
                    vertical: GTokens.space8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (metadata.isNotEmpty)
                        Text(metadata.join(' · '), style: muted),
                      Text(
                        GTokens.westernDigits(comment.text),
                        textDirection: GStrings.contentDirection(
                          context,
                          comment.text,
                        ),
                        style: type.labelMedium,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Comments in reading order, each with its reply depth.
Iterable<(Comment, int)> _thread(
  List<Comment> comments, [
  int depth = 0,
]) sync* {
  for (final comment in comments) {
    yield (comment, depth);
    yield* _thread(comment.replies, depth + 1);
  }
}

String _date(DateTime date) => date.toUtc().toIso8601String().split('T').first;
