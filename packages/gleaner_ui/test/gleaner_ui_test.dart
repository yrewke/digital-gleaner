import 'dart:io';

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_ui/gleaner_ui.dart';
import 'package:yaml/yaml.dart';

class _PackageTestBundle extends CachingAssetBundle {
  // Flutter bundles this package's assets without a namespace when it is the test root.
  @override
  Future<ByteData> load(String key) =>
      rootBundle.load(key.replaceFirst('packages/gleaner_ui/', ''));
}

final _assets = _PackageTestBundle();

Widget _host(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TextDirection direction = TextDirection.ltr,
  bool reducedMotion = false,
}) => MaterialApp(
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  supportedLocales: const [Locale('en'), Locale('ar')],
  locale: Locale(direction == TextDirection.rtl ? 'ar' : 'en'),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
    child: child!,
  ),
  theme: GleanerTheme.build(
    theme: brightness == Brightness.dark ? ThemeChoice.dark : ThemeChoice.light,
  ),
  home: Directionality(
    textDirection: direction,
    child: DefaultAssetBundle(
      bundle: _assets,
      child: Scaffold(body: child),
    ),
  ),
);

void main() {
  test('ink and background swap, with exact ink alpha steps', () {
    const dark = GTokens(Brightness.dark);
    const light = GTokens(Brightness.light);
    expect(dark.bg, const Color(0xFF05070A));
    expect(dark.ink, const Color(0xFFEEF1F4));
    expect(light.bg, dark.ink);
    expect(light.ink, dark.bg);
    for (final colors in [dark, light]) {
      expect(colors.a1, colors.ink.withValues(alpha: .64));
      expect(colors.a2, colors.ink.withValues(alpha: .34));
      expect(colors.a3, colors.ink.withValues(alpha: .14));
      expect(colors.a4, colors.ink.withValues(alpha: .07));
    }
  });

  test('display digits use Western forms', () {
    expect(
      GTokens.westernDigits('٠١٢٣٤٥٦٧٨٩ / ۰۱۲۳۴۵۶۷۸۹'),
      '0123456789 / 0123456789',
    );
  });

  for (final mode in FontMode.values) {
    test('${mode.name} uses the expected heading and body fonts', () {
      const pixel = 'packages/gleaner_ui/DSLatin';
      const fallback = ['packages/gleaner_ui/DSArabicPixel'];
      final theme = GleanerTheme.build(theme: ThemeChoice.dark, fontMode: mode);
      final heading = theme.textTheme.displayMedium!;
      final body = theme.textTheme.bodyMedium!;
      expect(heading.fontSize, 32);
      expect(body.fontSize, 14);
      expect(heading.fontFamily, mode == FontMode.plain ? isNull : pixel);
      expect(
        heading.fontFamilyFallback,
        mode == FontMode.plain ? isNull : fallback,
      );
      expect(body.fontFamily, mode == FontMode.pixel ? pixel : isNull);
      expect(
        body.fontFamilyFallback,
        mode == FontMode.pixel ? fallback : isNull,
      );
    });
  }

  test('the basket matches the design with and without grain', () {
    final empty = [
      ...List.filled(8, '................'),
      '.bbbbbbbbbbbbbb.',
      '.b.b.b.b.b.b.bb.',
      '..bbbbbbbbbbbb..',
      '..b.b.b.b.b.bb..',
      '...bbbbbbbbbb...',
      '...b.b.b.b.bb...',
      '....bbbbbbbb....',
      '................',
    ];
    expect(basketAt(0, null), empty);
    expect(basketAt(3, null), [
      ...empty.take(5),
      '......gggg......',
      '....gggggggg....',
      '..gggggggggggg..',
      ...empty.skip(8),
    ]);
    expect(basketAt(0, 4), [...empty]..[4] = '........g.......');
    expect(basketAt(3, 5), basketAt(3, null));
  });

  testWidgets('basket loop follows the design tick order', (tester) async {
    await tester.pumpWidget(_host(const PixelBasketLoop()));
    PixelBasket basket() => tester.widget(find.byType(PixelBasket));

    expect(basket().level, 0);
    expect(basket().drop, isNull);
    await tester.pump(const Duration(milliseconds: 170));
    expect(basket().drop, 1);
    await tester.pump(const Duration(milliseconds: 6 * 170));
    expect(basket().level, 1);
    expect(basket().drop, 0);
    await tester.pump(const Duration(milliseconds: 14 * 170));
    expect(basket().level, 3);
    expect(basket().drop, isNull);
    await tester.pump(const Duration(milliseconds: 7 * 170));
    expect(basket().level, 0);
    expect(basket().drop, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('basket progress reserves the full heap for completion', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const PixelBasketProgress(fraction: .99)));
    final filling = tester.widget<PixelBasket>(find.byType(PixelBasket));
    expect(filling.level, 2);
    expect(filling.drop, 0);
    await tester.pumpWidget(_host(const PixelBasketProgress(fraction: 1)));
    final full = tester.widget<PixelBasket>(find.byType(PixelBasket));
    expect(full.level, 3);
    expect(full.drop, isNull);
  });

  testWidgets('basket loop stops and clears its falling grain', (tester) async {
    const basket = PixelBasketLoop();
    await tester.pumpWidget(_host(basket));
    await tester.pump(const Duration(milliseconds: 340));
    expect(tester.widget<PixelBasket>(find.byType(PixelBasket)).drop, 2);

    await tester.pumpWidget(_host(basket, reducedMotion: true));
    await tester.pump(const Duration(seconds: 2));
    final still = tester.widget<PixelBasket>(find.byType(PixelBasket));
    expect(still.level, 0);
    expect(still.drop, isNull);
  });

  testWidgets('basket progress exposes its value and stays still', (
    tester,
  ) async {
    const basket = PixelBasketProgress(fraction: .7);
    await tester.pumpWidget(
      _host(basket, direction: TextDirection.rtl, reducedMotion: true),
    );
    final node = tester.getSemantics(find.byWidget(basket));
    expect(node.label, const GStrings(Locale('ar')).t('a11y.progress'));
    expect(node.value, '70%');
    await tester.pump(const Duration(seconds: 2));
    final still = tester.widget<PixelBasket>(find.byType(PixelBasket));
    expect(still.level, 2);
    expect(still.drop, isNull);
  });

  testWidgets('running stages stop scheduling stripe frames', (tester) async {
    const stages = GStages(stages: [GStage.on, GStage.run, GStage.off]);
    await tester.pumpWidget(_host(stages));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(_host(stages, reducedMotion: true));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('reduced motion keeps the selected cursor visible', (
    tester,
  ) async {
    const cursor = GSelectionCursor();
    final block = find.descendant(
      of: find.byWidget(cursor),
      matching: find.byType(ColoredBox),
    );
    await tester.pumpWidget(_host(cursor));
    await tester.pump(const Duration(milliseconds: 500));
    expect(block, findsNothing);
    await tester.pumpWidget(_host(cursor, reducedMotion: true));
    await tester.pump(const Duration(seconds: 1));
    expect(block, findsOneWidget);
  });

  testWidgets('reduced motion shows the complete typewriter text at once', (
    tester,
  ) async {
    const title = 'Digital Gleaner (الحاصد الرقمي)';
    await tester.pumpWidget(
      _host(
        const GTypewriter(title),
        reducedMotion: true,
        direction: TextDirection.rtl,
      ),
    );
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    expect(
      tester.widget<Text>(find.text(title)).textDirection,
      TextDirection.ltr,
    );
  });

  testWidgets('reduced motion presents the final banner count immediately', (
    tester,
  ) async {
    const strings = GStrings(Locale('en'));
    await tester.pumpWidget(
      _host(
        GAchievementBanner(
          title: strings.t('achievement.reap'),
          label: strings.t('cmts'),
          count: 78,
        ),
        reducedMotion: true,
      ),
    );
    expect(find.text('78'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  testWidgets('reduced motion moves the toggle directly to its new state', (
    tester,
  ) async {
    const strings = GStrings(Locale('ar'));
    var value = false;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => GToggle(
            value: value,
            label: strings.t('chap'),
            onChanged: (next) => setState(() => value = next),
          ),
        ),
        direction: TextDirection.rtl,
        reducedMotion: true,
      ),
    );
    final toggle = find.byType(GToggle);
    await tester.tap(toggle);
    await tester.pump();
    final knob = find.descendant(
      of: toggle,
      matching: find.byType(PositionedDirectional),
    );
    expect(
      tester.widget<PositionedDirectional>(knob).start,
      GTokens.toggleTravel,
    );
  });

  for (final brightness in Brightness.values) {
    for (final direction in TextDirection.values) {
      testWidgets(
        'gallery fits a 360 px viewport in ${brightness.name}/${direction.name}',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(360, 640);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          await tester.pumpWidget(
            _host(
              const BrandGallery(),
              brightness: brightness,
              direction: direction,
            ),
          );
          expect(find.byType(GInputField), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.scrollUntilVisible(
            find.byType(GSheet),
            180,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pump(const Duration(milliseconds: 170));
          expect(find.byType(GSheet), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets('only directional icons request mirroring, in RTL', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        _host(
          const Row(children: [GIcon('chevron-right'), GIcon('file-text')]),
          direction: direction,
        ),
      );
      final pictures = find.byType(SvgPicture);
      final chevron = tester.widget<SvgPicture>(pictures.first);
      expect(Directionality.of(tester.element(pictures.first)), direction);
      expect(chevron.matchTextDirection, isTrue);
      expect(
        tester.widget<SvgPicture>(pictures.last).matchTextDirection,
        isFalse,
      );
    }
  });

  testWidgets('chip selected colours swap foreground and background', (
    tester,
  ) async {
    const colors = GTokens(Brightness.dark);
    for (final pressed in [false, true]) {
      await tester.pumpWidget(
        _host(GChip(label: 'Comments', onPressed: () {}, pressed: pressed)),
      );
      final button = tester.widget<TextButton>(find.byType(TextButton));
      expect(
        button.style!.foregroundColor!.resolve({}),
        pressed ? colors.bg : colors.a1,
      );
      expect(
        button.style!.backgroundColor!.resolve({}),
        pressed ? colors.ink : colors.bg.withValues(alpha: 0),
      );
    }
  });

  testWidgets('desktop Enter activates the advertised action', (tester) async {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var activations = 0;
    const enter = '⏎';
    for (final platform in [TargetPlatform.windows, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpWidget(
        _host(
          GButton(
            key: ValueKey(platform),
            label: 'Reap',
            shortcut: enter,
            onPressed: () => activations++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(enter),
        platform == TargetPlatform.windows ? findsOneWidget : findsNothing,
      );
      if (platform == TargetPlatform.windows) {
        final button = tester.widget<TextButton>(find.byType(TextButton));
        final shape = button.style!.shape!.resolve({})!;
        expect(
          shape
              .getOuterPath(const Rect.fromLTWH(0, 0, 44, 44))
              .contains(const Offset(1, 1)),
          isFalse,
        );
        expect(
          shape
              .getOuterPath(const Rect.fromLTWH(0, 0, 44, 44))
              .contains(const Offset(1, 5)),
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(activations, 1);
      }
    }
  });

  for (final brightness in Brightness.values) {
    for (final direction in TextDirection.values) {
      testWidgets(
        'brand controls fit and honor reduced motion in ${brightness.name}/${direction.name}',
        (tester) async {
          final strings = GStrings(
            Locale(direction == TextDirection.rtl ? 'ar' : 'en'),
          );
          final word = strings.t('advanced.confirmWord');
          var confirmed = 0;
          var on = false;
          await tester.pumpWidget(
            _host(
              Center(
                child: SizedBox(
                  width: 280,
                  child: ListView(
                    children: [
                      GCornerTicks(
                        child: GSegmented(
                          labels: [strings.t('over'), strings.t('chap')],
                          selectedIndex: 0,
                          onChanged: (_) {},
                        ),
                      ),
                      GTabs(
                        labels: [
                          strings.t('over'),
                          strings.t('trans'),
                          strings.t('cmts'),
                        ],
                        counts: const [null, 928, 42],
                        selectedIndex: 1,
                        onChanged: (_) {},
                      ),
                      const GSelectionCursor(key: ValueKey('cursor')),
                      GTypewriter(strings.t('home.empty')),
                      GAchievementBanner(
                        title: strings.t('achievement.reap'),
                        label: strings.t('cmts'),
                        count: 92,
                      ),
                      GBadge(
                        icon: 'comment-text',
                        label: strings.t('cmts'),
                        count: 38,
                      ),
                      StatefulBuilder(
                        builder: (context, setState) => GToggle(
                          value: on,
                          label: strings.t('chap'),
                          onChanged: (value) => setState(() => on = value),
                        ),
                      ),
                      GTypeConfirm(
                        word: word,
                        confirmLabel: strings.t('advanced.allow'),
                        onConfirmed: () => confirmed++,
                      ),
                    ],
                  ),
                ),
              ),
              brightness: brightness,
              direction: direction,
              reducedMotion: true,
            ),
          );
          final cursor = find.descendant(
            of: find.byKey(const ValueKey('cursor')),
            matching: find.byType(ColoredBox),
          );
          expect(cursor, findsOneWidget);
          expect(find.text(strings.t('home.empty')), findsOneWidget);
          expect(find.text('92'), findsOneWidget);
          expect(find.text('928'), findsOneWidget);
          expect(find.text('38'), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 500));
          expect(cursor, findsOneWidget);

          final toggle = find.byType(GToggle);
          final knob = find.descendant(
            of: toggle,
            matching: find.byType(PositionedDirectional),
          );
          expect(tester.widget<PositionedDirectional>(knob).start, 0);
          await tester.tap(toggle);
          await tester.pump();
          expect(
            tester.widget<PositionedDirectional>(knob).start,
            GTokens.toggleTravel,
          );

          final field = find.byType(TextField);
          final allow = find.widgetWithText(
            GButton,
            strings.t('advanced.allow'),
          );
          await tester.ensureVisible(allow);
          for (final input in ['?', word.characters.first, '$word ']) {
            await tester.enterText(field, input);
            await tester.pump();
            expect(tester.widget<GButton>(allow).onPressed, isNull);
          }
          await tester.enterText(field, word);
          await tester.pump();
          expect(tester.widget<GButton>(allow).onPressed, isNotNull);
          await tester.ensureVisible(allow);
          await tester.tap(allow);
          expect(confirmed, 1);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets('motion blinks, counts up, types and dismisses', (tester) async {
    const showcase = Column(
      children: [
        GSelectionCursor(key: ValueKey('cursor')),
        GTypewriter('Start now'),
        GAchievementBanner(
          title: 'Reap complete',
          label: 'Comments',
          count: 30,
        ),
      ],
    );
    await tester.pumpWidget(_host(showcase));
    final cursor = find.descendant(
      of: find.byKey(const ValueKey('cursor')),
      matching: find.byType(ColoredBox),
    );
    expect(cursor, findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(cursor, findsNothing);
    expect(find.text('8'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.text('Start now'), findsWidgets);
    expect(find.text('30'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Reap complete'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('both declared font families have all source files', () {
    final pubspec =
        loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
    final flutter = pubspec['flutter'] as YamlMap;
    final fonts = (flutter['fonts'] as YamlList).cast<YamlMap>();
    expect(fonts.map((entry) => entry['family']), ['DSLatin', 'DSArabicPixel']);
    final arabic = (fonts.last['fonts'] as YamlList).cast<YamlMap>();
    expect(arabic.map((entry) => entry['weight']), [400, 700]);
    for (final family in fonts) {
      final assets = (family['fonts'] as YamlList).cast<YamlMap>();
      for (final font in assets) {
        final asset = font['asset'] as String;
        expect(File(asset).existsSync(), isTrue, reason: 'Missing font $asset');
      }
    }
  });
}
