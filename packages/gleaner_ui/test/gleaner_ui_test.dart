import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
}) => MaterialApp(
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
