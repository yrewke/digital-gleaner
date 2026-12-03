Status: ready

# Task 002: brand kit in gleaner_ui

Read `TEAM.md` first. You are the Codex worker. Work only in `packages/gleaner_ui/`.

If `packages/gleaner_ui/pubspec.yaml` does not exist (task 001 failed), stop at once and report that.

## Goal

A brand kit that every screen will use: colour tokens, fonts and font modes, icons, the pixel basket with its progress animation, and the base components seen in `design/index.html`. No screens in this task.

## Sources (read them; copy values, do not invent)

- Brand rules: `E:\Digital Shadow\VI\skills\digital-shadow-brand\SKILL.md` (colours, type, font modes, pixel sizes, icons).
- Component styles: `design/index.html`, the `<style>` block (lines 1 to 112). Names below refer to its CSS classes.
- Basket pixel data and animation: `design/index.html`, the `BASKET`, `HEAPS`, `basketAt` code near line 300.

## Do

1. **Fonts.** Run, from the repo root:
   `python "E:/Digital Shadow/VI/skills/digital-shadow-brand/tools/fonts.py" --langs ar,en --format ttf --out packages/gleaner_ui/assets/fonts`
   Keep the licence files it writes. Declare in `pubspec.yaml` the families `DSLatin` (the DS-Latin file, IBM MDA) and `DSArabicPixel` (Regular 400, Bold 700). Do not ship Noto and do not use `Mx437_IBM_MDA`, `AVHershey*`, `3270-*` or `bedstead`.
2. **Tokens** in `lib/src/tokens.dart`: `bg = #05070A`, `ink = #EEF1F4`, and the four alpha steps of ink from the design `:root` (`--a1` 64%, `--a2` 34%, `--a3` 14%, `--a4` as in the file). Light theme swaps bg and ink. No other colours. Radii 8, 12, 24, 999 and spacing used in the CSS.
3. **Theme** in `lib/src/theme.dart`: `GleanerTheme.build({required Brightness brightness, required FontMode fontMode})` returning a `ThemeData`. `enum FontMode { mixed, plain, pixel }`, default `mixed`. Mixed: text of 24 px and up uses the pixel face, smaller text uses the plain face. Plain face: leave `fontFamily` unset (platform default; Noto is used only when installed). Pixel face: `fontFamily: 'DSLatin'` with `fontFamilyFallback: ['DSArabicPixel']`. Digits are always Western. Heading sizes on the pixel grids from SKILL.md (Latin 16/32/48, Arabic 24/32/48).
4. **Icons.** Copy only the pixelarticons the design uses (search `I('` in `design/index.html`) with
   `python "E:/Digital Shadow/VI/skills/digital-shadow-brand/tools/icons.py" copy <names...> --out packages/gleaner_ui/assets/icons`
   Add `flutter_svg` and a `GIcon(name, {size = 24})` widget that tints with the current text colour and mirrors directional icons (chevrons, arrows) in RTL.
5. **Pixel basket** in `lib/src/basket.dart`: port `BASKET`, `HEAPS` and `basketAt(level, drop)` exactly. `PixelBasket(level: 0..3, drop: int?, pixelSize: 2)` paints with `CustomPainter`, one square per pixel, no anti-aliasing, colour = ink. `PixelBasketLoop(pixelSize)` animates like the design's `loop` mode (same tick order). `PixelBasketProgress(fraction)` maps 0..1 to level 0..3 with a falling grain while below 1.
6. **Components** in `lib/src/components/`, one file each, matching the CSS: `GButton` (filled, `ghost`, `wide`), `GIconButton` (`.ibtn`), `GChip` (`.chip`, pressed state), `GSegmented` (`.seg`), `GInputField` (`.input`), `GOptionRow` (`.opt`: icon, label, optional small hint, trailing widget), `GToggle`, `GTabs` (`.tabs`), `GStatusRow` (`.status`), `GBar` (`.bar`, segmented progress) and `GStages` (`.stages` with on/run/off), `GThumb` (`.thumb` with duration badge; takes an `ImageProvider`, never saves images), `GSheet` (`.sheet`), `GSectionLabel` (`.sec`).
7. **Exports.** `lib/gleaner_ui.dart` exports tokens, theme, `GIcon`, basket and all components. Remove the placeholder from task 001.
8. **Gallery.** `lib/src/gallery.dart`: `BrandGallery` widget that shows every component and the basket in dark and light, Arabic and English. Not wired into `app/`.

## Tests (in `packages/gleaner_ui/test/`)

- Tokens: exact hex values; light theme swaps bg and ink.
- Theme: for each `FontMode`, a 32 px heading style and a 14 px body style get the expected family (`DSLatin` or null).
- Basket: `basketAt(0, null)` equals the design's empty basket rows; level 3 has the full heap; a drop row places exactly one grain in column 8.
- Widgets: pump `BrandGallery` in dark/light and `TextDirection.rtl`/`ltr` with no exceptions and no overflow; `GIcon('chevron-right')` is mirrored in RTL only; `GChip` pressed state swaps colours.
- Fonts: a test reads `pubspec.yaml` and checks both families and that every declared font file exists.

## Do not

- Do not edit anything outside `packages/gleaner_ui/`.
- Do not add colours, accent tokens or fonts beyond the brand rules.
- Do not add golden image tests (they differ across machines).
- Do not start the Android emulator.

## Done when

Follow "Tonight's mode" in `TEAM.md`: write the tests but do not run `flutter test`, `flutter analyze` or any build. `flutter pub get` is allowed.

- All files above exist, and the tests are written so they should pass.
- Code is written to pass `flutter analyze` with no issues (it will be run on 2026-12-04).
- Committed on `main` with message `feat(ui): brand kit: tokens, fonts, icons, pixel basket, base components`.

## Report

Write a short report: files created, the commands you ran with results, the icon names copied, and anything left undone or any value you could not find in the sources.
