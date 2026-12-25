import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:gleaner_ui/gleaner_ui.dart';
import 'package:gleaner_ui/src/screens/collection_date_sheet.dart';

const _videoUrl = 'https://www.youtube.com/watch?v=gleaner0001';
const _collectionUrl = 'https://www.youtube.com/@gleaner-example';

class _TestAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) =>
      rootBundle.load(key.replaceFirst('packages/gleaner_ui/', ''));
}

class _UnusedExportSink implements ExportSink {
  @override
  Future<String> save(String fileName, List<int> bytes) async =>
      throw UnimplementedError();

  @override
  Future<void> copyText(String text) async => throw UnimplementedError();
}

class _RecordingExportSink implements ExportSink {
  final saves = <(String, List<int>)>[];
  final copies = <String>[];

  @override
  Future<String> save(String fileName, List<int> bytes) async {
    saves.add((fileName, bytes));
    return '/exports/$fileName';
  }

  @override
  Future<void> copyText(String text) async => copies.add(text);
}

class _ProgressEngine extends FakeGleanerEngine {
  final events = StreamController<ReapEvent>();

  @override
  Stream<ReapEvent> reap(ReapRequest request) => events.stream;
}

class _OptionsEngine extends FakeGleanerEngine {
  @override
  List<OptionSpec> get options => [
    ...super.options,
    const OptionSpec(
      id: 'choice',
      type: OptionType.choice,
      section: OptionSection.network,
      labelKey: 'settings.theme',
      defaultValue: 'dark',
      choices: [
        OptionChoice('dark', 'settings.theme.dark'),
        OptionChoice('light', 'settings.theme.light'),
      ],
    ),
    const OptionSpec(
      id: 'number',
      type: OptionType.number,
      section: OptionSection.network,
      labelKey: 'minDuration',
      defaultValue: 5,
      min: 1,
      max: 10,
    ),
    const OptionSpec(
      id: 'text',
      type: OptionType.text,
      section: OptionSection.network,
      labelKey: 'collection.search',
      defaultValue: '',
    ),
  ];
}

class _UpdateEngine extends FakeGleanerEngine {
  @override
  Future<EngineStatus> status() async => const EngineStatus(
    version: '2026.11.23',
    ready: true,
    jsRuntimeOk: false,
    jsRuntimeProblem: 'qjs.exe missing',
  );

  @override
  Stream<UpdateEvent> update() async* {
    for (final stage in UpdateStage.values) {
      yield UpdateProgress(stage, 0.5);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    yield const UpdateFinished(UpdateOutcome.rolledBack, '2026.11.23');
  }
}

class _CollectionEngine extends FakeGleanerEngine {
  final requests = <ListRequest>[];

  @override
  Future<CollectionPage> list(ListRequest request) async {
    requests.add(request);
    final page = await super.list(request);
    return CollectionPage(
      url: page.url,
      kind: page.kind,
      title: page.title,
      tab: page.tab,
      availableTabs: page.availableTabs,
      entries: page.entries,
      hasMore: request.limit == 50,
    );
  }
}

class _GatedQueueEngine extends FakeGleanerEngine {
  _GatedQueueEngine() : super(step: Duration.zero);

  final gates = <Completer<void>>[];

  @override
  Stream<ReapEvent> reap(ReapRequest request) async* {
    final gate = Completer<void>();
    gates.add(gate);
    yield const ReapProgress(ReapStage.transcript);
    await gate.future;
    yield* super.reap(request);
  }
}

Future<GleanerServices> _mount(
  WidgetTester tester,
  GStrings strings, {
  required FakeGleanerEngine engine,
  Widget home = const HomeScreen(),
  Map<String, WidgetBuilder> routes = const {},
  DateTime Function()? now,
  Future<void> Function(Duration)? wait,
  ExportSink? exportSink,
  ThemeChoice theme = ThemeChoice.dark,
  Size viewport = const Size(360, 760),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = viewport;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final store = MemoryStore();
  final services = GleanerServices(
    engine: engine,
    settings: SettingsController(store),
    queue: ReapQueue(engine: engine, store: store, now: now, wait: wait),
    history: ReapHistory(store),
    exportSink: exportSink ?? _UnusedExportSink(),
  );
  await tester.pumpWidget(
    DefaultAssetBundle(
      bundle: _TestAssets(),
      child: GleanerScope(
        services: services,
        child: MaterialApp(
          theme: GleanerTheme.build(theme: theme),
          locale: strings.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
          routes: routes,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final context = tester.element(find.byWidget(home));
  expect(
    Directionality.of(context),
    strings.locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
  );
  expect(
    Theme.of(context).brightness,
    theme == ThemeChoice.dark ? Brightness.dark : Brightness.light,
  );
  expect(tester.takeException(), isNull);
  return services;
}

Future<Object> _pendingExports(WidgetTester tester) {
  final builder = find.descendant(
    of: find.byType(ExportSheet),
    matching: find.byWidgetPredicate(
      (widget) => widget is FutureBuilder<Object>,
    ),
  );
  return tester.widget<FutureBuilder<Object>>(builder).future!;
}

void main() {
  final surfaces = <String, FutureOr<Widget> Function(FakeGleanerEngine)>{
    'home': (_) => const HomeScreen(),
    'video': (_) => VideoScreen(video: sampleReap().video),
    'collection': (engine) async => CollectionScreen(
      page: (await engine.probe(_collectionUrl) as CollectionProbe).page,
    ),
    'queue': (_) => const QueueScreen(),
    'result': (_) => ResultScreen(reaps: [sampleReap()], appVersion: '1'),
    'settings': (_) => const SettingsScreen(),
    'about': (_) => const AboutScreen(appVersion: '1'),
    'advanced': (_) => const AdvancedScreen(platform: 'youtube'),
    'share': (_) => const ShareSheet(url: _videoUrl),
    'export': (_) => ExportSheet(pack: samplePack()),
    'comment presets': (_) => const CommentPresetSheet(
      settings: ReapSettings(
        preset: CommentPreset.custom,
        customLimits: CommentLimits(),
      ),
    ),
    'collection date': (_) => const CollectionDateSheet(date: null),
    'gallery': (_) => const Scaffold(body: BrandGallery()),
  };
  for (final locale in [const Locale('ar'), const Locale('en')]) {
    for (final theme in ThemeChoice.values) {
      for (final MapEntry(key: name, value: build) in surfaces.entries) {
        testWidgets(
          'accessibility $name ${locale.languageCode}/${theme.name}',
          (tester) async {
            tester.platformDispatcher.accessibilityFeaturesTestValue =
                const FakeAccessibilityFeatures(disableAnimations: true);
            addTearDown(
              tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
            );
            final engine = _OptionsEngine();
            final home = await build(engine);
            final strings = GStrings(locale);
            Future<void> mount() async {
              await _mount(
                tester,
                strings,
                engine: engine,
                home: home,
                theme: theme,
                viewport: const Size(360, 640),
              );
            }

            if (home is ExportSheet) {
              await tester.runAsync(() async {
                await mount();
                await _pendingExports(tester);
              });
              await tester.pumpAndSettle();
            } else {
              await mount();
            }
            if (home is QueueScreen) {
              final services = GleanerScope.of(
                tester.element(find.byWidget(home)),
              );
              await services.queue.pause();
              await services.queue.add(
                sampleReap().video,
                const ReapSettings(),
              );
              await tester.pumpAndSettle();
            }
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            for (final scale in [1.5, 2.0]) {
              tester.platformDispatcher.textScaleFactorTestValue = scale;
              await tester.pumpAndSettle();
              final context = tester.element(find.byWidget(home));
              expect(MediaQuery.textScalerOf(context).scale(10), 10 * scale);
              expect(tester.takeException(), isNull);
            }
            Future<void> check() async {
              expect(tester.takeException(), isNull);
              await expectLater(
                tester,
                meetsGuideline(androidTapTargetGuideline),
              );
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
              await expectLater(tester, meetsGuideline(textContrastGuideline));
            }

            await check();
            if (home is CollectionScreen || home is QueueScreen) {
              final title = find.text(sampleReap().video.title);
              await tester.scrollUntilVisible(
                title,
                120,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.pumpAndSettle();
              await check();
            }
            if (home is ResultScreen) {
              for (final key in ['trans', 'cmts', 'chap']) {
                final tab = find.widgetWithText(TextButton, strings.t(key));
                await tester.ensureVisible(tab.first);
                await tester.tap(tab.first);
                await tester.pumpAndSettle();
                await check();
              }
            }
          },
        );
      }
    }
  }

  testWidgets('accessibility keeps URLs left-to-right on Arabic Home', (
    tester,
  ) async {
    const url = 'https://www.youtube.com/watch?v=gleaner0001&list=sample_01';
    const strings = GStrings(Locale('ar'));
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return call.method == 'Clipboard.getData' ? {'text': url} : null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _mount(tester, strings, engine: FakeGleanerEngine());
    expect(
      tester.widget<Text>(find.text(url)).textDirection,
      TextDirection.ltr,
    );
    final input = find.byType(TextField);
    await tester.enterText(input, url);
    await tester.pump();
    expect(tester.widget<TextField>(input).textDirection, TextDirection.ltr);
    expect(tester.takeException(), isNull);
  });

  testWidgets('accessibility narrow date sheet accepts a typed date', (
    tester,
  ) async {
    const strings = GStrings(Locale('en'));
    const date = '12/03/2025';
    final engine = _CollectionEngine();
    final probe = await engine.probe(_collectionUrl) as CollectionProbe;
    await _mount(
      tester,
      strings,
      engine: engine,
      home: CollectionScreen(page: probe.page),
      viewport: const Size(320, 640),
    );
    await tester.tap(find.text(strings.t('sinceDate')));
    await tester.pumpAndSettle();
    expect(find.byType(InputDatePickerFormField), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), date);
    final apply = find.text(strings.t('apply'));
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(engine.requests.last.since, DateTime.utc(2025, 12, 3));
    expect(tester.takeException(), isNull);
  });

  for (final locale in [const Locale('ar'), const Locale('en')]) {
    final strings = GStrings(locale);
    group(locale.languageCode, () {
      testWidgets('advanced applies typed registry values after validation', (
        tester,
      ) async {
        Map<String, Object>? applied;
        await _mount(
          tester,
          strings,
          engine: _OptionsEngine(),
          home: Builder(
            builder: (context) => Scaffold(
              body: GButton(
                label: strings.t('adv'),
                onPressed: () async {
                  applied = await Navigator.of(context)
                      .pushNamed<Map<String, Object>>('/advanced');
                },
              ),
            ),
          ),
          routes: {
            '/advanced': (_) => const AdvancedScreen(platform: 'youtube'),
          },
        );
        await tester.tap(find.text(strings.t('adv')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byWidgetPredicate(
            (widget) =>
                widget is GToggle &&
                widget.label == strings.t('opt.chapters.label'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.t('opt.translate_to.label')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();
        final choice = find.text(strings.t('settings.theme.light'));
        await tester.ensureVisible(choice);
        await tester.tap(choice);
        await tester.pumpAndSettle();
        expect(
          find
              .ancestor(of: choice, matching: find.byType(GOptionRow))
              .evaluate()
              .single
              .widget,
          isA<GOptionRow>().having((row) => row.selected, 'selected', true),
        );

        final number = find.byKey(const ValueKey('number'));
        final text = find.byKey(const ValueKey('text'));
        await tester.ensureVisible(number);
        await tester.enterText(number, '11');
        await tester.tap(find.text(strings.t('apply')));
        await tester.pumpAndSettle();
        expect(applied, isNull);
        expect(find.text(strings.t('advanced.invalid')), findsOneWidget);
        await tester.enterText(number, '7');
        await tester.ensureVisible(text);
        await tester.enterText(text, 'custom text');
        await tester.tap(find.text(strings.t('apply')));
        await tester.pumpAndSettle();
        expect(applied, {
          'chapters': false,
          'translate_to': 'en',
          'choice': 'light',
          'number': 7,
          'text': 'custom text',
        });
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'advanced disables other platforms and asks for consent once',
        (tester) async {
          final services = await _mount(
            tester,
            strings,
            engine: FakeGleanerEngine(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    for (final platform in ['vimeo', 'youtube'])
                      GButton(
                        label: platform,
                        onPressed: () => Navigator.of(context)
                            .pushNamed<Map<String, Object>>(
                              '/advanced',
                              arguments: platform,
                            ),
                      ),
                  ],
                ),
              ),
            ),
            routes: {
              '/advanced': (context) => AdvancedScreen(
                platform: ModalRoute.settingsOf(context)!.arguments! as String,
              ),
            },
          );
          Finder toggle(String id) => find.byWidgetPredicate(
            (widget) =>
                widget is GToggle && widget.label == strings.t('opt.$id.label'),
          );
          await tester.tap(find.text('vimeo'));
          await tester.pumpAndSettle();
          expect(tester.widget<GToggle>(toggle('live_chat')).onChanged, isNull);
          expect(find.textContaining('youtube'), findsWidgets);
          await tester.tap(find.byTooltip(strings.t('close')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('youtube'));
          await tester.pumpAndSettle();
          final sponsor = toggle('sponsorblock');
          await tester.tap(sponsor);
          await tester.pumpAndSettle();
          expect(find.byType(GTypeConfirm), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(GTypeConfirm),
              matching: find.textContaining('sponsor.ajay.app'),
            ),
            findsOneWidget,
          );
          await tester.tap(find.text(strings.t('cancel')));
          await tester.pumpAndSettle();
          expect(tester.widget<GToggle>(sponsor).value, isFalse);
          expect(await services.hasOptionConsent('sponsorblock'), isFalse);
          await tester.tap(sponsor);
          await tester.pumpAndSettle();
          final consent = find.byType(GTypeConfirm);
          await tester.enterText(
            find.descendant(of: consent, matching: find.byType(TextField)),
            strings.t('advanced.confirmWord'),
          );
          await tester.pump();
          await tester.tap(
            find.widgetWithText(GButton, strings.t('advanced.allow')),
          );
          await tester.pumpAndSettle();
          expect(await services.hasOptionConsent('sponsorblock'), isTrue);
          await tester.tap(sponsor);
          await tester.pumpAndSettle();
          await tester.tap(sponsor);
          await tester.pumpAndSettle();
          expect(find.byType(GTypeConfirm), findsNothing);
          expect(tester.widget<GToggle>(sponsor).value, isTrue);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('settings saves appearance and shows engine update stages', (
        tester,
      ) async {
        final services = await _mount(
          tester,
          strings,
          engine: _UpdateEngine(),
          home: const SettingsScreen(),
        );
        final light = find.text(strings.t('settings.theme.light'));
        await tester.ensureVisible(light);
        await tester.tap(light);
        final pixel = find.text(strings.t('settings.font.pixel'));
        await tester.ensureVisible(pixel);
        await tester.tap(pixel);
        await tester.pumpAndSettle();
        expect(services.settings.current.theme, ThemeChoice.light);
        expect(services.settings.current.fontMode, FontMode.pixel);
        expect(find.textContaining('qjs.exe missing'), findsOneWidget);
        final update = find.widgetWithText(
          GButton,
          strings.t('settings.checkUpdate'),
        );
        await tester.ensureVisible(update);
        await tester.tap(update);
        await tester.pump();
        for (final stage in UpdateStage.values) {
          expect(
            find.text(strings.t('update.stage.${stage.name}')),
            findsOneWidget,
          );
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.pumpAndSettle();
        expect(
          find.text(
            strings.withValue('update.outcome.rolledBack', '2026.11.23'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'about shows credit and versions and copies the last 20 errors',
        (tester) async {
          final sink = _RecordingExportSink();
          final services = await _mount(
            tester,
            strings,
            engine: FakeGleanerEngine(),
            home: const AboutScreen(appVersion: '1.2.3'),
            exportSink: sink,
          );
          expect(find.text(strings.t('credit')), findsOneWidget);
          expect(find.text('${strings.t('ver')} 1.2.3'), findsOneWidget);
          expect(find.text('${strings.t('upd')} 2026.11.23'), findsOneWidget);
          expect(find.text(strings.t('about.source')), findsNothing);
          for (var i = 0; i < 22; i++) {
            services.diagnostics.record(
              GleanerError(ErrorCode.unknown, detail: 'Detail [$i]'),
            );
          }
          await tester.pump();
          final copy = find.widgetWithText(GButton, strings.t('export.copy'));
          await tester.ensureVisible(copy);
          await tester.tap(copy);
          await tester.pumpAndSettle();
          expect(sink.copies.single, contains('2026.11.23'));
          expect(sink.copies.single, contains('Detail [2]'));
          expect(sink.copies.single, contains('Detail [21]'));
          expect(sink.copies.single, isNot(contains('Detail [1]')));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'result shows overview, transcript languages and comment replies',
        (tester) async {
          final reap = sampleReap();
          await _mount(
            tester,
            strings,
            engine: FakeGleanerEngine(),
            home: ResultScreen(reaps: [reap], appVersion: '1.0.0'),
          );
          expect(find.text(reap.video.title), findsOneWidget);
          expect(find.text(reap.video.channel!), findsOneWidget);
          expect(find.text(reap.description!), findsOneWidget);
          expect(find.text(reap.chapters.first.title), findsOneWidget);
          expect(find.text('1,000'), findsOneWidget);
          for (final key in ['over', 'trans', 'cmts']) {
            expect(find.text(strings.t(key)), findsOneWidget);
          }

          await tester.tap(find.text(strings.t('trans')));
          await tester.pumpAndSettle();
          final arabic = find.text('مرحبًا بكم.');
          final timestamp = find.text('00:00:01');
          expect(tester.widget<Text>(arabic).textDirection, TextDirection.rtl);
          expect(
            tester.widget<Text>(timestamp).textDirection,
            TextDirection.ltr,
          );
          await tester.tap(find.text(strings.t('language.en')));
          await tester.pumpAndSettle();
          expect(arabic, findsNothing);
          expect(
            tester.widget<Text>(find.text('Welcome.')).textDirection,
            TextDirection.ltr,
          );

          await tester.tap(find.text(strings.t('cmts')));
          await tester.pumpAndSettle();
          final parent = tester.getRect(find.text('Sample comment 1'));
          final reply = tester.getRect(find.text('Sample reply 1').first);
          expect(reply.top, greaterThan(parent.bottom));
          if (locale.languageCode == 'ar') {
            expect(reply.right, lessThan(parent.right));
          } else {
            expect(reply.left, greaterThan(parent.left));
          }
          expect(find.text(strings.commentCount(60, null)), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('result shows replies below the second level', (
        tester,
      ) async {
        const video = VideoSummary(
          id: 'v',
          url: 'https://example.com/v',
          platform: 'example',
          title: 'Nested',
        );
        await _mount(
          tester,
          strings,
          engine: FakeGleanerEngine(),
          home: ResultScreen(
            appVersion: '1.0.0',
            reaps: [
              Reap(
                video: video,
                reapedAt: DateTime.utc(2026, 12, 4),
                engineVersion: 'test',
                request: const ReapSettings(),
                comments: const [
                  Comment(
                    id: 'a',
                    text: 'Top',
                    replies: [
                      Comment(
                        id: 'b',
                        text: 'Reply',
                        replies: [Comment(id: 'c', text: 'Nested reply')],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
        await tester.tap(find.text(strings.t('cmts')));
        await tester.pumpAndSettle();
        expect(find.text('Nested reply'), findsOneWidget);
        expect(find.text(strings.commentCount(3, null)), findsOneWidget);
        expect(find.text(strings.t('warn.partialComments')), findsNothing);
      });

      testWidgets('comments that could not be read are not "no comments"', (
        tester,
      ) async {
        await _mount(
          tester,
          strings,
          engine: FakeGleanerEngine(),
          home: ResultScreen(
            appVersion: '1.0.0',
            reaps: [
              Reap(
                video: const VideoSummary(
                  id: 'v',
                  url: 'https://example.com/v',
                  platform: 'example',
                  title: 'Unread',
                  commentCount: 529,
                ),
                reapedAt: DateTime.utc(2026, 12, 25),
                engineVersion: 'test',
                request: const ReapSettings(),
                warnings: const [
                  ReapWarning(WarningCode.partialComments, '0 of 529'),
                ],
              ),
            ],
          ),
        );
        await tester.tap(find.text(strings.t('cmts')));
        await tester.pumpAndSettle();
        expect(find.text(strings.commentCount(0, 529)), findsOneWidget);
        expect(find.text(strings.t('warn.partialComments')), findsOneWidget);
      });

      testWidgets('export saves each format and copies Markdown', (
        tester,
      ) async {
        final pack = samplePack();
        const exporter = GleanerPackExporter();
        final sink = _RecordingExportSink();
        final services = (await tester.runAsync(() async {
          final services = await _mount(
            tester,
            strings,
            engine: FakeGleanerEngine(),
            exportSink: sink,
            home: ExportSheet(pack: pack),
          );
          await _pendingExports(tester);
          return services;
        }))!;
        await tester.pumpAndSettle();
        final formats = [
          (
            ExportFormat.json,
            'export.json',
            'json',
            utf8.encode(exporter.toJson(pack)),
          ),
          (
            ExportFormat.markdown,
            'export.md',
            'md',
            utf8.encode(exporter.toMarkdown(pack)),
          ),
          (ExportFormat.csv, 'export.csv', 'csv', exporter.toCsv(pack)),
        ];
        for (final (format, label, extension, bytes) in formats) {
          final fileName = exporter.fileName(pack, format);
          expect(
            find.text(
              strings.withValue(
                'export.bytes',
                strings.groupedCount(bytes.length),
              ),
            ),
            findsWidgets,
          );
          await tester.tap(find.text(strings.t(label)));
          await _settleReal(tester);
          final (savedName, savedBytes) = sink.saves.last;
          expect(savedName, fileName);
          expect(savedName, endsWith('.$extension'));
          expect(savedBytes, bytes);
          final path = '/exports/$fileName';
          expect(find.text(path), findsOneWidget);
          expect(services.history.entries.first.savedPaths, [path]);
        }
        await tester.tap(find.text(strings.t('export.copy')));
        await _settleReal(tester);
        expect(sink.copies, [exporter.toMarkdown(pack)]);
        expect(sink.saves, hasLength(3));
        expect(services.history.entries, hasLength(3));
        expect(tester.takeException(), isNull);
      });

      testWidgets('result opens one pack for all queue reaps', (tester) async {
        final engine = FakeGleanerEngine(step: Duration.zero);
        final first = sampleReap();
        final page = await engine.list(const ListRequest(_collectionUrl));
        final second = Reap(
          video: page.entries[1],
          reapedAt: first.reapedAt,
          engineVersion: first.engineVersion,
          request: first.request,
        );
        final sink = _RecordingExportSink();
        final services = await _mount(
          tester,
          strings,
          engine: engine,
          exportSink: sink,
          home: ResultScreen(reaps: [first, second], appVersion: '1.0.0'),
        );
        await tester.tap(find.text(strings.withValue('resultPosition', 2)));
        await tester.pumpAndSettle();
        expect(find.text(second.video.title), findsOneWidget);
        await tester.tap(find.text(strings.t('export')));
        final formats = {
          for (final format in ['json', 'md', 'csv', 'copy'])
            strings.t('export.$format'),
        };
        final buttons = find.ancestor(
          of: find.byWidgetPredicate(
            (widget) => widget is Text && formats.contains(widget.data),
          ),
          matching: find.byType(TextButton),
        );
        final sizes = find.textContaining(
          strings.withValue('export.bytes', '').trim(),
        );
        final preparing = find.bySemanticsLabel(strings.t('export.preparing'));
        await tester.runAsync(() async {
          await tester.pump();
          expect(find.byType(PixelBasketLoop), findsOneWidget);
          expect(preparing, findsOneWidget);
          expect(buttons, findsNWidgets(4));
          expect(
            tester
                .widgetList<TextButton>(buttons)
                .every((button) => !button.enabled),
            isTrue,
          );
          expect(sizes, findsNothing);
          await _pendingExports(tester);
        });
        await tester.pumpAndSettle();
        expect(find.byType(PixelBasketLoop), findsNothing);
        expect(preparing, findsNothing);
        expect(sizes, findsNWidgets(4));
        expect(
          tester
              .widgetList<TextButton>(buttons)
              .every((button) => button.enabled),
          isTrue,
        );
        await tester.tap(find.text(strings.t('export.json')));
        await tester.pumpAndSettle();
        final (name, bytes) = sink.saves.single;
        expect(name, matches(r'^gleaner-pack-\d{4}-\d{2}-\d{2}-\d{4}\.json$'));
        final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        final videos = json['videos'] as List<dynamic>;
        expect(videos.map((video) => video['id']), [
          first.video.id,
          second.video.id,
        ]);
        expect(services.history.entries, hasLength(2));
        for (final entry in services.history.entries) {
          expect(entry.savedPaths, ['/exports/$name']);
        }
        expect(tester.takeException(), isNull);
      });

      Future<void> submit(WidgetTester tester, String url) async {
        await tester.enterText(find.byType(TextField), url);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      testWidgets('home probes a pasted video and opens the video page', (
        tester,
      ) async {
        await _mount(
          tester,
          strings,
          engine: FakeGleanerEngine(),
          routes: {
            '/video': (context) => VideoScreen(
              video: ModalRoute.settingsOf(context)!.arguments! as VideoSummary,
            ),
          },
        );
        await submit(tester, 'Watch $_videoUrl!');
        final video = tester.widget<VideoScreen>(find.byType(VideoScreen));
        expect(video.video.url, _videoUrl);
        expect(tester.takeException(), isNull);
      });

      testWidgets('home opens the collection route after probing', (
        tester,
      ) async {
        Object? argument;
        await _mount(
          tester,
          strings,
          engine: FakeGleanerEngine(),
          routes: {
            '/collection': (context) {
              argument = ModalRoute.settingsOf(context)!.arguments;
              return const SizedBox.shrink();
            },
          },
        );
        await submit(tester, _collectionUrl);
        expect(
          argument,
          isA<CollectionPage>().having(
            (page) => page.url,
            'url',
            _collectionUrl,
          ),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('desktop Enter opens the video and Escape goes back', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await _mount(
          tester,
          strings,
          engine: FakeGleanerEngine(),
          routes: {
            '/video': (context) => VideoScreen(
              video: ModalRoute.settingsOf(context)!.arguments! as VideoSummary,
            ),
          },
        );
        await tester.enterText(find.byType(TextField), _videoUrl);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(VideoScreen), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
      });

      testWidgets('collection filters, loads more, and queues two videos', (
        tester,
      ) async {
        final engine = _CollectionEngine();
        final probe = await engine.probe(_collectionUrl) as CollectionProbe;
        final services = await _mount(
          tester,
          strings,
          engine: engine,
          home: CollectionScreen(page: probe.page),
          routes: {'/queue': (_) => const QueueScreen()},
        );
        await services.queue.pause();
        expect(engine.requests.single.tab, CollectionTab.videos);
        expect(engine.requests.single.skipReaped, isTrue);
        expect(engine.requests.single.limit, 50);

        await tester.tap(find.text(strings.t('sinceDate')));
        await tester.pumpAndSettle();
        expect(find.byType(CalendarDatePicker), findsOneWidget);
        await tester.tap(find.text(strings.t('apply')));
        await tester.pumpAndSettle();
        final since = engine.requests.last.since!;
        expect(since.isUtc, isTrue);
        await tester.tap(
          find.text(
            strings.withValue(
              'sinceValue',
              since.toIso8601String().split('T').first,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.t('clearDate')));
        await tester.pumpAndSettle();
        expect(engine.requests.last.since, isNull);

        await tester.tap(find.text(strings.t('minDuration')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.withValue('minutes', 5)));
        await tester.pumpAndSettle();
        expect(engine.requests.last.minDuration, const Duration(minutes: 5));
        await tester.tap(find.text(strings.withValue('minDurationValue', 5)));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.t('all')));
        await tester.pumpAndSettle();
        expect(engine.requests.last.minDuration, isNull);

        await tester.tap(find.text(strings.t('chShorts')));
        await tester.pumpAndSettle();
        expect(engine.requests.last.tab, CollectionTab.shorts);

        await tester.tap(find.text(strings.t('skip')));
        await tester.pumpAndSettle();
        expect(engine.requests.last.skipReaped, isFalse);
        final list = find.descendant(
          of: find.byType(CollectionScreen),
          matching: find.byType(Scrollable),
        );
        final more = find.text(strings.t('loadMore'));
        await tester.scrollUntilVisible(more, 100, scrollable: list);
        await tester.pumpAndSettle();
        await tester.tap(more);
        await tester.pumpAndSettle();
        expect(engine.requests.last.limit, 100);
        expect(engine.requests.last.tab, CollectionTab.shorts);
        expect(engine.requests.last.skipReaped, isFalse);

        final videos = (await engine.list(engine.requests.last)).entries;
        for (final video in videos.take(2)) {
          final title = find.text(video.title);
          await tester.scrollUntilVisible(title, -100, scrollable: list);
          await tester.tap(title);
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text(strings.withValue('reapVideos', 2)));
        await tester.pumpAndSettle();
        expect(find.byType(QueueScreen), findsOneWidget);
        expect(
          services.queue.current.items.map((item) => item.video.id),
          videos.take(2).map((video) => video.id),
        );
        for (final item in services.queue.current.items) {
          expect(
            item.settings.preset,
            services.settings.current.defaultReap.preset,
          );
          expect(
            item.settings.transcriptLangs,
            services.settings.current.defaultReap.transcriptLangs,
          );
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('queue keeps order, opens a result, and clears ready', (
        tester,
      ) async {
        final engine = _GatedQueueEngine();
        final videos = (await engine.list(const ListRequest(_collectionUrl)))
            .entries
            .take(3)
            .toList();
        var now = DateTime.utc(2026, 12, 4);
        final pace = Completer<void>();
        Object? result;
        final services = await _mount(
          tester,
          strings,
          engine: engine,
          home: const QueueScreen(),
          now: () => now,
          wait: (_) => pace.future,
          routes: {
            '/result': (context) {
              result = ModalRoute.settingsOf(context)?.arguments;
              return const SizedBox.shrink();
            },
          },
        );
        final queue = services.queue;
        final queued = strings.t('queued');
        await queue.addAll(videos, services.settings.current.defaultReap);
        await tester.pump();
        expect(find.text(queued), findsNWidgets(2));
        expect(find.byType(GStages), findsOneWidget);
        engine.gates.first.complete();
        await tester.pump();
        now = now.add(const Duration(seconds: 11));
        pace.complete();
        await tester.pump();
        expect(find.text(strings.t('done')), findsOneWidget);
        expect(find.text(strings.t('st2')), findsOneWidget);
        expect(find.text(queued), findsOneWidget);
        expect(queue.current.items.map((item) => item.status), [
          QueueStatus.done,
          QueueStatus.running,
          QueueStatus.waiting,
        ]);
        final titlePositions = videos
            .map((video) => tester.getTopLeft(find.text(video.title)).dy)
            .toList();
        expect(titlePositions, orderedEquals([...titlePositions]..sort()));

        await tester.tap(find.text(videos.first.title));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(result, same(queue.current.items.first.reap));
        Navigator.of(
          tester.element(find.byType(QueueScreen, skipOffstage: false)),
        ).pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.byTooltip(strings.t('pauseQueue')));
        await tester.pump();
        expect(queue.current.isPaused, isTrue);
        engine.gates.last.complete();
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.t('clearDone')));
        await tester.pumpAndSettle();
        expect(find.text(strings.t('done')), findsNothing);
        expect(queue.current.items.single.video.id, videos.last.id);
        expect(queue.current.items.single.status, QueueStatus.waiting);
        expect(tester.takeException(), isNull);
      });

      testWidgets('queue retry re-queues a failed item', (tester) async {
        final engine = FakeGleanerEngine(
          nextError: const GleanerError(ErrorCode.unavailable),
        );
        final services = await _mount(
          tester,
          strings,
          engine: engine,
          home: const QueueScreen(),
        );
        final queue = services.queue;
        await queue.add(
          sampleReap().video,
          services.settings.current.defaultReap,
        );
        await tester.pumpAndSettle();
        expect(queue.current.items.single.status, QueueStatus.failed);
        expect(find.text(strings.error(ErrorCode.unavailable)), findsOneWidget);
        await tester.tap(find.byTooltip(strings.t('pauseQueue')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.t('retry')));
        await tester.pumpAndSettle();
        expect(queue.current.items.single.status, QueueStatus.waiting);
        expect(find.text(strings.t('queued')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('queue shows when rate-limited reaping will resume', (
        tester,
      ) async {
        const delay = Duration(minutes: 2);
        final engine = FakeGleanerEngine(
          nextError: const GleanerError(
            ErrorCode.rateLimited,
            retryAfter: delay,
          ),
        );
        final now = DateTime.utc(2026, 12, 4);
        final backoff = Completer<void>();
        final services = await _mount(
          tester,
          strings,
          engine: engine,
          home: const QueueScreen(),
          now: () => now,
          wait: (_) => backoff.future,
        );
        final queue = services.queue;
        final video = sampleReap().video;
        await queue.add(video, services.settings.current.defaultReap);
        await tester.pumpAndSettle();
        expect(queue.current.items.single.status, QueueStatus.paused);
        final context = tester.element(find.byType(QueueScreen));
        final localizations = MaterialLocalizations.of(context);
        final resumes = now.add(delay).toLocal();
        final date = localizations.formatCompactDate(resumes);
        final time = localizations.formatTimeOfDay(
          TimeOfDay.fromDateTime(resumes),
        );
        expect(
          find.text(strings.withValue('queueResumesAt', '$date $time')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await queue.pause();
        backoff.complete();
        await tester.pump();
      });

      testWidgets('home shows an unavailable error inline', (tester) async {
        await _mount(
          tester,
          strings,
          engine: FakeGleanerEngine(
            nextError: const GleanerError(ErrorCode.unavailable),
          ),
        );
        await submit(tester, _videoUrl);
        expect(find.text(strings.t('err.unavailable')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('video queues selected options and follows event order', (
        tester,
      ) async {
        final engine = _ProgressEngine();
        final video = sampleReap().video;
        Object? result;
        final services = await _mount(
          tester,
          strings,
          engine: engine,
          home: VideoScreen(video: video),
          routes: {
            '/advanced': (context) => Scaffold(
              body: GButton(
                label: strings.t('apply'),
                onPressed: () =>
                    Navigator.of(context)
                        .pop<Map<String, Object>>({'chapters': false}),
              ),
            ),
            '/result': (context) {
              result = ModalRoute.settingsOf(context)!.arguments;
              return const SizedBox.shrink();
            },
          },
        );
        GChip chip(CommentPreset preset) => tester.widget<GChip>(
          find.widgetWithText(GChip, strings.commentPreset(preset)),
        );
        expect(chip(CommentPreset.standard).pressed, isTrue);
        await tester.tap(find.text(strings.commentPreset(CommentPreset.light)));
        await tester.pumpAndSettle();
        expect(chip(CommentPreset.light).pressed, isTrue);
        await tester.tap(find.text(strings.t('advRow')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.t('apply')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.t('reap')));
        await tester.pump();
        final settings = services.queue.current.items.single.settings;
        expect(settings.preset, CommentPreset.light);
        expect(settings.advanced, {'chapters': false});

        List<GStage> stages() =>
            tester.widget<GStages>(find.byType(GStages)).stages;
        engine.events.add(const ReapProgress(ReapStage.info));
        await tester.pump();
        await tester.pump();
        expect(stages(), [GStage.run, GStage.off, GStage.off, GStage.off]);
        engine.events.add(
          const ReapProgress(ReapStage.comments, done: 12, total: 100),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text('12/100'), findsOneWidget);
        expect(stages(), [GStage.on, GStage.off, GStage.off, GStage.run]);
        engine.events.add(const ReapProgress(ReapStage.description));
        await tester.pump();
        await tester.pump();
        expect(stages(), [GStage.on, GStage.run, GStage.off, GStage.on]);
        final reap = sampleReap();
        engine.events.add(ReapDone(reap));
        unawaited(engine.events.close());
        await tester.pumpAndSettle();
        expect(result, (freshReap: reap));
        expect(tester.takeException(), isNull);
      });

      for (final url in [_videoUrl, _collectionUrl]) {
        testWidgets(
          'share sheet probes ${url == _videoUrl ? 'video' : 'collection'}',
          (tester) async {
            await _mount(
              tester,
              strings,
              engine: FakeGleanerEngine(),
              home: Builder(
                builder: (context) => Scaffold(
                  body: GButton(
                    label: strings.t('open'),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => ShareSheet(url: url),
                    ),
                  ),
                ),
              ),
              routes: {
                '/collection': (_) => Scaffold(body: Text(strings.t('col'))),
              },
            );
            await tester.tap(find.text(strings.t('open')));
            await tester.pumpAndSettle();
            expect(find.byType(GSheet), findsOneWidget);
            if (url == _videoUrl) {
              expect(find.text(strings.t('reap')), findsOneWidget);
              expect(find.text(strings.t('advRow')), findsOneWidget);
            } else {
              await tester.tap(find.text(strings.t('openCollection')));
              await tester.pumpAndSettle();
              expect(find.text(strings.t('col')), findsOneWidget);
            }
            expect(tester.takeException(), isNull);
          },
        );
      }

      testWidgets('custom preset uses null limits for empty fields', (
        tester,
      ) async {
        ReapSettings? selected;
        const advanced = {'chapters': false};
        await _mount(
          tester,
          strings,
          engine: FakeGleanerEngine(),
          home: Builder(
            builder: (context) => Scaffold(
              body: GButton(
                label: strings.t('open'),
                onPressed: () async {
                  selected = await CommentPresetSheet.show(
                    context,
                    const ReapSettings(advanced: advanced),
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.text(strings.t('open')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.t('custom_p')));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNWidgets(2));
        await tester.tap(find.text(strings.t('apply')));
        await tester.pumpAndSettle();
        expect(selected!.preset, CommentPreset.custom);
        expect(selected!.limits.top, isNull);
        expect(selected!.limits.repliesPer, isNull);
        expect(selected!.advanced, advanced);
        expect(tester.takeException(), isNull);
      });
    });
  }
}

/// Runs pending real-loop work (services built inside runAsync), then a frame.
Future<void> _settleReal(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}
