import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../basket.dart';
import '../components/g_button.dart';
import '../components/g_chip.dart';
import '../components/g_icon_button.dart';
import '../components/g_sheet.dart';
import '../components/g_status_row.dart';
import '../components/g_thumb.dart';
import '../icon.dart';
import '../scope.dart';
import '../strings.dart';
import '../components/g_shortcut.dart';
import '../tokens.dart';
import 'collection_date_sheet.dart';

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key, required this.page});

  final CollectionPage page;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  static const _latestPageSize = 50;
  static const _fullPageSize = 500;
  late var _page = widget.page;
  late var _tab = widget.page.tab;
  final _selected = <String>{};
  GleanerEngine? _engine;
  var _latestOnly = true;
  var _limit = _latestPageSize;
  int get _pageSize => _latestOnly ? _latestPageSize : _fullPageSize;
  DateTime? _since;
  Duration? _minDuration;
  var _skipReaped = true;
  var _request = 0;
  var _loading = true;
  var _showEntries = false;
  var _adding = false;
  ErrorCode? _listError;
  ErrorCode? _addError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final engine = GleanerScope.of(context).engine;
    if (identical(engine, _engine)) return;
    _engine = engine;
    _list(reset: true);
  }

  Future<void> _list({bool reset = false}) async {
    final request = ++_request;
    setState(() {
      if (reset) {
        _limit = _pageSize;
        _selected.clear();
        _showEntries = false;
        _addError = null;
      }
      _loading = true;
      _listError = null;
    });
    try {
      final page = await _engine!.list(
        ListRequest(
          widget.page.url,
          tab: _tab,
          limit: _limit,
          since: _since,
          minDuration: _minDuration,
          skipReaped: _skipReaped,
        ),
      );
      if (!mounted || request != _request) return;
      setState(() {
        _page = page;
        _selected.retainAll(page.entries.map((video) => video.url));
        _showEntries = true;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _listError = error is GleanerError ? error.code : ErrorCode.unknown;
        _loading = false;
      });
    }
  }

  Future<void> _chooseDate() async {
    final choice = await CollectionDateSheet.show(context, _since);
    if (!mounted || choice == null || choice.date == _since) return;
    _since = choice.date;
    await _list(reset: true);
  }

  Future<void> _chooseDuration() async {
    final strings = GStrings.of(context);
    final minutes = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => GSheet(
        children: [
          Text(strings.t('minDuration')),
          Wrap(
            spacing: GTokens.space8,
            runSpacing: GTokens.space8,
            children: [
              for (final minutes in [0, 5, 10, 20, 60])
                GChip(
                  label: minutes == 0
                      ? strings.t('all')
                      : strings.withValue('minutes', minutes),
                  pressed: minutes == (_minDuration?.inMinutes ?? 0),
                  choice: true,
                  onPressed: () => Navigator.of(context).pop(minutes),
                ),
            ],
          ),
        ],
      ),
    );
    if (!mounted || minutes == null) return;
    final duration = minutes == 0 ? null : Duration(minutes: minutes);
    if (duration == _minDuration) return;
    _minDuration = duration;
    await _list(reset: true);
  }

  Future<void> _reap() async {
    if (_adding || _loading || _selected.isEmpty) return;
    final services = GleanerScope.of(context);
    final videos = {
      for (final video in _page.entries)
        if (_selected.contains(video.url)) video.url: video,
    };
    setState(() {
      _adding = true;
      _addError = null;
    });
    try {
      final ids = await services.queue.addAll(
        videos.values,
        services.settings.current.defaultReap,
      );
      if (!mounted) return;
      GCollectionQueued(ids).dispatch(context);
      setState(_selected.clear);
      await Navigator.of(context).pushNamed<void>('/queue');
    } catch (error) {
      if (mounted) {
        setState(() {
          _addError = error is GleanerError ? error.code : ErrorCode.unknown;
        });
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final type = Theme.of(context).textTheme;
    final muted = type.bodySmall?.copyWith(color: GTokens.of(context).a1);
    final videos = _showEntries ? _page.entries : const <VideoSummary>[];
    final allSelected =
        videos.isNotEmpty && videos.every((v) => _selected.contains(v.url));
    final reap = _adding || _loading || _selected.isEmpty ? null : _reap;
    return GActionShortcuts(
      onEnter: reap,
      onEscape: () => Navigator.of(context).maybePop(),
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.all(GTokens.space16),
                child: Column(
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _page.title.isEmpty
                                    ? strings.t('col')
                                    : GTokens.westernDigits(_page.title),
                                style: type.titleLarge,
                              ),
                              Text(
                                strings.t('collection.${_page.kind.name}'),
                                style: muted,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: GTokens.space6,
                      runSpacing: GTokens.space4,
                      children: [
                        for (final tab in _page.availableTabs)
                          GChip(
                            label: strings.t(switch (tab) {
                              CollectionTab.videos => 'chVideos',
                              CollectionTab.shorts => 'chShorts',
                              CollectionTab.live => 'chLive',
                            }),
                            pressed: _tab == tab,
                            choice: true,
                            onPressed: _adding || _tab == tab
                                ? null
                                : () {
                                    _tab = tab;
                                    _list(reset: true);
                                  },
                          ),
                      ],
                    ),
                    Wrap(
                      spacing: GTokens.space6,
                      runSpacing: GTokens.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const GIcon('filter', size: 16),
                        GChip(
                          label: strings.withValue(
                            'latestLimit',
                            _latestPageSize,
                          ),
                          pressed: _latestOnly,
                          onPressed: _adding
                              ? null
                              : () {
                                  _latestOnly = !_latestOnly;
                                  _list(reset: true);
                                },
                        ),
                        GChip(
                          label: _since == null
                              ? strings.t('sinceDate')
                              : strings.withValue(
                                  'sinceValue',
                                  _since!.toIso8601String().split('T').first,
                                ),
                          pressed: _since != null,
                          onPressed: _adding ? null : _chooseDate,
                        ),
                        GChip(
                          label: _minDuration == null
                              ? strings.t('minDuration')
                              : strings.withValue(
                                  'minDurationValue',
                                  _minDuration!.inMinutes,
                                ),
                          pressed: _minDuration != null,
                          onPressed: _adding ? null : _chooseDuration,
                        ),
                        GChip(
                          label: strings.t('skip'),
                          pressed: _skipReaped,
                          onPressed: _adding
                              ? null
                              : () {
                                  _skipReaped = !_skipReaped;
                                  _list(reset: true);
                                },
                        ),
                      ],
                    ),
                    Row(
                      spacing: GTokens.space8,
                      children: [
                        GButton(
                          ghost: true,
                          label: strings.t('selAll'),
                          icon: allSelected ? 'checkbox-on' : 'checkbox',
                          onPressed: _loading || _adding || videos.isEmpty
                              ? null
                              : () => setState(() {
                                  if (allSelected) {
                                    _selected.clear();
                                  } else {
                                    _selected.addAll(videos.map((v) => v.url));
                                  }
                                }),
                        ),
                        Expanded(
                          child: Text(
                            strings.withValue(
                              'selectedVideos',
                              _selected.length,
                            ),
                            textAlign: TextAlign.end,
                            style: muted,
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: videos.length + 1,
                        itemBuilder: (context, index) {
                          if (index == videos.length) {
                            if (_loading) {
                              return GStatusRow(
                                title: strings.t('listingVideos'),
                                leading: const PixelBasketLoop(),
                              );
                            }
                            if (_listError case final error?) {
                              return GStatusRow(
                                title: strings.error(error),
                                trailing: GIconButton(
                                  icon: 'refresh',
                                  tooltip: strings.t('retry'),
                                  onPressed: _adding ? null : () => _list(),
                                ),
                              );
                            }
                            if (_page.hasMore) {
                              return GButton(
                                ghost: true,
                                label: strings.t('loadMore'),
                                onPressed: _adding
                                    ? null
                                    : () {
                                        _limit += _pageSize;
                                        _list();
                                      },
                              );
                            }
                            return videos.isEmpty
                                ? Text(strings.t('noVideos'))
                                : const SizedBox.shrink();
                          }
                          final video = videos[index];
                          final selected = _selected.contains(video.url);
                          return Semantics(
                            checked: selected,
                            child: InkWell(
                              onTap: _loading || _adding
                                  ? null
                                  : () => setState(() {
                                      if (selected) {
                                        _selected.remove(video.url);
                                      } else {
                                        _selected.add(video.url);
                                      }
                                    }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: GTokens.space8,
                                ),
                                child: Row(
                                  spacing: GTokens.space8,
                                  children: [
                                    GIcon(
                                      selected ? 'checkbox-on' : 'checkbox',
                                      size: 16,
                                    ),
                                    GThumb(
                                      width: 96,
                                      height: 54,
                                      image: video.thumbnailUrl == null
                                          ? null
                                          : NetworkImage(video.thumbnailUrl!),
                                      duration: video.duration == null
                                          ? null
                                          : strings.formatDuration(
                                              video.duration!,
                                            ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            GTokens.westernDigits(video.title),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (video.viewCount case final views?)
                                            Text(
                                              '${strings.formatNumber(views)} ${strings.t('views')}',
                                              style: muted,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (_addError case final error?)
                      Semantics(
                        liveRegion: true,
                        child: Text(strings.error(error)),
                      ),
                    GButton(
                      label: strings.withValue('reapVideos', _selected.length),
                      icon: 'download',
                      shortcut: strings.t('shortcut.enter'),
                      onPressed: reap,
                      wide: true,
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
}
