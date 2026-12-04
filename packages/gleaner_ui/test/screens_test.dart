import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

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

class _ProgressEngine extends FakeGleanerEngine {
  final events = StreamController<ReapEvent>();

  @override
  Stream<ReapEvent> reap(ReapRequest request) => events.stream;
}

Future<GleanerServices> _mount(
  WidgetTester tester,
  GStrings strings, {
  required FakeGleanerEngine engine,
  Widget home = const HomeScreen(),
  Map<String, WidgetBuilder> routes = const {},
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final store = MemoryStore();
  final services = GleanerServices(
    engine: engine,
    settings: SettingsController(store),
    queue: ReapQueue(engine: engine, store: store),
    history: ReapHistory(store),
    exportSink: _UnusedExportSink(),
  );
  await tester.pumpWidget(
    DefaultAssetBundle(
      bundle: _TestAssets(),
      child: GleanerScope(
        services: services,
        child: MaterialApp(
          theme: GleanerTheme.build(theme: ThemeChoice.dark),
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
  expect(Theme.of(context).brightness, Brightness.dark);
  expect(tester.takeException(), isNull);
  return services;
}

void main() {
  for (final locale in [const Locale('ar'), const Locale('en')]) {
    final strings = GStrings(locale);
    group(locale.languageCode, () {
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
        expect(stages(), [GStage.run, GStage.off, GStage.off, GStage.off]);
        engine.events.add(
          const ReapProgress(ReapStage.comments, done: 12, total: 100),
        );
        await tester.pump();
        expect(find.text('12/100'), findsOneWidget);
        expect(stages(), [GStage.on, GStage.off, GStage.off, GStage.run]);
        engine.events.add(const ReapProgress(ReapStage.description));
        await tester.pump();
        expect(stages(), [GStage.on, GStage.run, GStage.off, GStage.on]);
        final reap = sampleReap();
        engine.events.add(ReapDone(reap));
        unawaited(engine.events.close());
        await tester.pumpAndSettle();
        expect(result, same(reap));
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
