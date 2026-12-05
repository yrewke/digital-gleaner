Status: planned

# Task 026: launcher icons and native splash (Android and Windows)

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` in `app/` only. Do not run local Android or Windows builds, and never start the emulator; CI builds both. Report in English.

## Background

Ahmed installed the CI APK on his phone. The launcher shows the default Flutter icon, and there is no splash. The official Gleaner mark lives in the brand skill:
- `E:\Digital Shadow\VI\skills\digital-shadow-brand\mark\gleaner\gleaner-glyph.svg`: a 16x16 pixel glyph, `currentColor`.
- `gleaner-dark.svg` and `gleaner-light.svg`.
- `png/`: `gleaner-dark-*.png`, `gleaner-light-*.png` and `gleaner-glyph-white-*.png` at 16 to 1024 px.

Colours: bg `#05070A`, ink `#EEF1F4` (dark); light swaps them.

## Do

1. **Same mark everywhere.** Compare the brand glyph with `basketAt(3, null)` in `packages/gleaner_ui/lib/src/basket.dart` and with the Windows icon from task 015 (`app/tool/make_icon.dart`, `app/windows/runner/resources/app_icon.ico`). The brand file is the source of truth. If they differ, regenerate the Windows `.ico` from the brand glyph (update `make_icon.dart` to read the glyph's rects, not the basket), and report the difference.
2. **Android launcher icon.**
   - Adaptive icon (`mipmap-anydpi-v26/ic_launcher.xml`): background colour `#05070A`, foreground = the glyph in ink, kept inside the 66 dp safe zone, pixels crisp (no smoothing). Prefer a vector drawable built from the glyph rects.
   - A `monochrome` layer for Android 13 themed icons.
   - Legacy PNGs in every `mipmap-*dpi` folder, from the brand PNGs or rendered from the glyph with nearest-neighbour scaling.
   - Set `android:label` to `Digital Gleaner` (Arabic label `الحاصد الرقمي` in `values-ar/strings.xml`) instead of `digital_gleaner`.
   Do it by hand or with a small script under `app/tool/`. Do not add `flutter_launcher_icons` unless a hand-made version is impossible; say why if you add it.
3. **Notification icon.** `drawable/ic_stat_gleaner.xml`: a white glyph on a transparent background, for the keep-awake or progress notification if the app shows one. Wire it wherever the app sets a notification small icon.
4. **Native splash.** Android: `launch_background.xml` (and `values-night`, plus the `v31` `windowSplashScreen*` attributes for Android 12+) shows the glyph centred on `#05070A` in dark, and on `#EEF1F4` with the dark glyph in light. No text and no animation. Windows: set the window background to `#05070A` before the first frame, so no white flash appears (in `app/windows/runner/`). Use `flutter_native_splash` only if the hand-made version is impossible.
5. **App start.** Keep the Flutter first frame on the same background colour so the splash hands over without a flash.

## Tests

- `app/test/icons_test.dart`: the adaptive XML and the monochrome layer exist, every `mipmap-*dpi` holds `ic_launcher.png` with the right pixel size, `android:label` is not `digital_gleaner`, and the Windows `.ico` matches the brand glyph (reuse the task 015 test).
- `flutter test` in `app/` passes.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent.
- Do not change `docs/DECISIONS-LOG.md`. List decisions in the report under "Decisions for the log".
- Do not touch `packages/gleaner_engine` (the engine engineer is working there).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
