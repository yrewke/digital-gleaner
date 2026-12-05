// Tagged as a whole so setUpAll is skipped too outside the goldens preset.
@Tags(['golden'])
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

const _package = 'packages/gleaner_ui/';
const _viewport = Size(360, 760);
const _plain = 'Golden Segoe UI';
const _symbols = 'Golden Segoe UI Symbol';

// Package-local tests bundle assets without the consumption-time prefix.
class _GoldenAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) =>
      rootBundle.load(key.replaceFirst(_package, ''));
}

class _UnusedExportSink implements ExportSink {
  @override
  Future<String> save(String fileName, List<int> bytes) async =>
      throw UnimplementedError();

  @override
  Future<void> copyText(String text) async => throw UnimplementedError();
}

Future<ByteData> _windowsFont(String name) async => ByteData.sublistView(
  await File('${Platform.environment['SystemRoot']}/Fonts/$name').readAsBytes(),
);

ThemeData _goldenTheme(ThemeChoice choice) {
  final theme = GleanerTheme.build(theme: choice);
  final text = theme.textTheme;
  // Flutter's test engine substitutes Ahem for the platform's plain fonts.
  return theme.copyWith(
    platform: TargetPlatform.windows,
    textTheme: text
        .apply(fontFamily: _plain, fontFamilyFallback: [_symbols])
        .copyWith(
          displayLarge: text.displayLarge,
          displayMedium: text.displayMedium,
          displaySmall: text.displaySmall,
          headlineLarge: text.headlineLarge,
          headlineMedium: text.headlineMedium,
          headlineSmall: text.headlineSmall,
        ),
  );
}

void main() {
  setUpAll(() async {
    expect(Platform.isWindows, isTrue, reason: 'Goldens require Windows.');
    await (FontLoader(
      '$_package${GleanerTheme.latin}',
    )..addFont(rootBundle.load('assets/fonts/DS-Latin.ttf'))).load();
    await (FontLoader('$_package${GleanerTheme.arabicPixel}')
          ..addFont(rootBundle.load('assets/fonts/DS-Arabic-Pixel.ttf'))
          ..addFont(rootBundle.load('assets/fonts/DS-Arabic-Pixel-Bold.ttf')))
        .load();
    await (FontLoader(_plain)
          ..addFont(_windowsFont('segoeui.ttf'))
          ..addFont(_windowsFont('segoeuib.ttf')))
        .load();
    await (FontLoader(_symbols)..addFont(_windowsFont('seguisym.ttf'))).load();
  });

  for (final theme in ThemeChoice.values) {
    for (final language in ['ar', 'en']) {
      for (final screen in [
        'home',
        'video',
        'collection',
        'queue',
        'result',
        'export-sheet',
        'settings',
        'advanced',
        'about',
        'comment-preset-sheet',
        'share-sheet',
      ]) {
        final name = '$screen-${theme.name}-$language';
        testWidgets(name, tags: ['golden'], (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = _viewport;
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );

          final pack = samplePack();
          final video = pack.reaps.single.video;
          final engine = FakeGleanerEngine(step: Duration.zero);
          final store = MemoryStore();
          final settings = GleanerSettings(theme: theme, locale: language);
          final services = GleanerServices(
            engine: engine,
            settings: SettingsController(store),
            queue: ReapQueue(
              engine: engine,
              store: store,
              now: () => pack.created,
            ),
            history: ReapHistory(store),
            exportSink: _UnusedExportSink(),
          );
          await services.settings.update(settings);
          await services.history.add(HistoryEntry(video, pack.created, []));
          if (screen == 'queue') {
            await services.queue.pause();
            await services.queue.add(video, settings.defaultReap);
          }

          final result = ResultScreen(
            reaps: pack.reaps,
            appVersion: pack.appVersion,
          );
          final home = switch (screen) {
            'home' || 'share-sheet' => const HomeScreen(),
            'video' => VideoScreen(video: video),
            'collection' => CollectionScreen(
              page: await engine.list(
                const ListRequest('https://www.youtube.com/@gleaner-example'),
              ),
            ),
            'queue' => const QueueScreen(),
            'result' || 'export-sheet' => result,
            'settings' || 'comment-preset-sheet' => const SettingsScreen(),
            'advanced' => const AdvancedScreen(platform: 'youtube'),
            'about' => AboutScreen(appVersion: pack.appVersion),
            _ => throw StateError('Unknown screen: $screen'),
          };

          final navigator = GlobalKey<NavigatorState>();
          final surface = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: surface,
              child: DefaultAssetBundle(
                bundle: _GoldenAssets(),
                child: GleanerScope(
                  services: services,
                  child: MaterialApp(
                    navigatorKey: navigator,
                    debugShowCheckedModeBanner: false,
                    theme: _goldenTheme(theme),
                    themeAnimationStyle: AnimationStyle.noAnimation,
                    locale: Locale(language),
                    supportedLocales: const [Locale('ar'), Locale('en')],
                    localizationsDelegates:
                        GlobalMaterialLocalizations.delegates,
                    home: home,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final context = navigator.currentState!.overlay!.context;
          switch (screen) {
            case 'export-sheet':
              // The production sheet computes export sizes in an isolate.
              await tester.runAsync(() async {
                unawaited(ExportSheet.show(context, pack));
                await tester.pump();
                final exports = find.descendant(
                  of: find.byType(ExportSheet),
                  matching: find.byWidgetPredicate(
                    (widget) => widget is FutureBuilder<Object>,
                  ),
                );
                await tester.widget<FutureBuilder<Object>>(exports).future!;
              });
            case 'comment-preset-sheet':
              unawaited(CommentPresetSheet.show(context, settings.defaultReap));
            case 'share-sheet':
              unawaited(
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  sheetAnimationStyle: AnimationStyle.noAnimation,
                  backgroundColor: Colors.transparent,
                  barrierColor: GTokens.of(context).bg.withValues(alpha: .64),
                  builder: (_) => ShareSheet(url: video.url),
                ),
              );
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byKey(surface),
            matchesGoldenFile('goldens/$name.png'),
          );
        });
      }
    }
  }
}
