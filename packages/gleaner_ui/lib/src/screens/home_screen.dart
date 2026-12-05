import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gleaner_core/gleaner_core.dart';

import '../basket.dart';
import '../components/g_button.dart';
import '../components/g_icon_button.dart';
import '../components/g_input_field.dart';
import '../components/g_section_label.dart';
import '../components/g_shortcut.dart';
import '../components/g_status_row.dart';
import '../icon.dart';
import '../scope.dart';
import '../strings.dart';
import '../theme.dart';
import '../components/g_typewriter.dart';
import '../tokens.dart';
import 'video_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _input = TextEditingController();
  late final AppLifecycleListener _lifecycle;
  var _clipboardVisit = 0;
  var _readThisVisit = false;
  String? _clipboardUrl;
  VideoSummary? _preview;
  ErrorCode? _error;
  var _probing = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.resumed) {
          unawaited(_readClipboard());
        } else {
          _clipboardVisit++;
          _readThisVisit = false;
        }
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_readClipboard());
      }
    });
  }

  Future<void> _readClipboard() async {
    if (_readThisVisit) return;
    _readThisVisit = true;
    final visit = _clipboardVisit;
    String? url;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      url = extractUrl(data?.text ?? '');
    } on PlatformException {
      // Clipboard access can fail while the window is regaining focus.
    }
    if (mounted && visit == _clipboardVisit) {
      setState(() => _clipboardUrl = url);
    }
  }

  Future<void> _submit(String input) async {
    if (_probing) return;
    final url = extractUrl(input);
    if (url == null) {
      setState(() => _error = ErrorCode.unsupportedLink);
      return;
    }
    FocusScope.of(context).unfocus();
    final engine = GleanerScope.of(context).engine;
    setState(() {
      _probing = true;
      _error = null;
    });
    try {
      final preview = engine.quickSummary(url);
      setState(() => _preview = preview);
      final probe = await engine.probe(url);
      if (!mounted) return;
      // Keep the quick summary visible for a frame even on a fast probe.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      switch (probe) {
        case VideoProbe(:final video):
          await Navigator.of(context)
              .pushNamed<void>('/video', arguments: video);
        case CollectionProbe(:final page):
          await Navigator.of(context)
              .pushNamed<void>('/collection', arguments: page);
      }
    } on GleanerError catch (error) {
      if (mounted) setState(() => _error = error.code);
    } finally {
      if (mounted) {
        setState(() {
          _probing = false;
          _preview = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = GStrings.of(context);
    final services = GleanerScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: GTokens.space16,
              ),
              child: Column(
                children: [
                  Row(
                    spacing: GTokens.space12,
                    children: [
                      const PixelBasket(level: 0),
                      Expanded(
                        child: Text(
                          strings.t('name'),
                          style: TextStyle(
                            fontSize: strings.locale.languageCode == 'ar'
                                ? 24
                                : 16,
                            fontFamily: GleanerTheme.latin,
                            fontFamilyFallback: const [
                              GleanerTheme.arabicPixel,
                            ],
                            package: 'gleaner_ui',
                            height: 1.6,
                          ),
                        ),
                      ),
                      GIconButton(
                        icon: 'settings-2',
                        tooltip: strings.t('settings'),
                        onPressed: () =>
                            Navigator.of(context).pushNamed<void>('/settings'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: StreamBuilder<QueueSnapshot>(
                      stream: services.queue.changes,
                      builder: (context, snapshot) {
                        final queue = snapshot.data ?? services.queue.current;
                        final count =
                            queue.counts[QueueStatus.waiting]! +
                            queue.counts[QueueStatus.running]! +
                            queue.counts[QueueStatus.paused]!;
                        return ListView(
                          padding: const EdgeInsetsDirectional.symmetric(
                            vertical: GTokens.space12,
                          ),
                          children: [
                            if (!_probing &&
                                _clipboardUrl == null &&
                                services.history.entries.isEmpty)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  bottom: GTokens.space12,
                                ),
                                child: GTypewriter(
                                  strings.t('home.empty'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                            GActionShortcuts(
                              autofocus: false,
                              onEnter: _probing
                                  ? null
                                  : () => _submit(_input.text),
                              child: GInputField(
                                hint: strings.t('pasteLink'),
                                controller: _input,
                                leadingIcon: 'link',
                                keyboardType: TextInputType.url,
                                onSubmitted: _submit,
                                trailing: GIconButton(
                                  icon: 'search',
                                  tooltip: strings.t('searchLink'),
                                  shortcut: strings.t('shortcut.enter'),
                                  onPressed: _probing
                                      ? null
                                      : () => _submit(_input.text),
                                ),
                              ),
                            ),
                            if (_error case final error?)
                              Semantics(
                                liveRegion: true,
                                child: GSectionLabel(strings.error(error)),
                              ),
                            if (_probing) ...[
                              const SizedBox(height: GTokens.space12),
                              if (_preview case final preview?)
                                VideoPreview(
                                  video: preview,
                                  compact: true,
                                  loading: true,
                                )
                              else
                                GStatusRow(
                                  title: strings.t('probing'),
                                  leading: const PixelBasketLoop(),
                                ),
                            ],
                            if (_clipboardUrl case final url?) ...[
                              const SizedBox(height: GTokens.space12),
                              GStatusRow(
                                leading: const GIcon('clipboard'),
                                title: strings.t('clip'),
                                subtitle: url,
                                subtitleDirection: TextDirection.ltr,
                                trailing: GButton(
                                  label: strings.t('paste'),
                                  onPressed: _probing
                                      ? null
                                      : () {
                                          _input.text = url;
                                          _submit(url);
                                        },
                                ),
                              ),
                            ],
                            if (queue.runningIndex != null) ...[
                              const SizedBox(height: GTokens.space12),
                              InkWell(
                                onTap: () =>
                                    Navigator.of(context)
                                        .pushNamed<void>('/queue'),
                                child: GStatusRow(
                                  leading: const PixelBasketLoop(),
                                  title: strings.t('fq'),
                                  subtitle:
                                      '${strings.formatNumber(count)} '
                                      '${strings.t('fqN')} · ${strings.t('reapingNow')}',
                                  trailing: const GIcon(
                                    'chevron-right',
                                    size: 16,
                                  ),
                                ),
                              ),
                            ],
                            if (services.history.entries.isNotEmpty) ...[
                              const SizedBox(height: GTokens.space12),
                              GSectionLabel(strings.t('recent')),
                              for (final entry in services.history.entries)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    top: GTokens.space8,
                                  ),
                                  child: InkWell(
                                    onTap: () => Navigator.of(context)
                                        .pushNamed<void>(
                                          '/result',
                                          arguments:
                                              queue.items
                                                  .where(
                                                    (item) =>
                                                        item.reap?.video.id ==
                                                            entry
                                                                .videoSummary
                                                                .id &&
                                                        item.reap?.reapedAt ==
                                                            entry.reapedAt,
                                                  )
                                                  .lastOrNull
                                                  ?.reap ??
                                              entry,
                                        ),
                                    child: VideoPreview(
                                      video: entry.videoSummary,
                                      compact: true,
                                    ),
                                  ),
                                ),
                            ],
                          ],
                        );
                      },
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
}
