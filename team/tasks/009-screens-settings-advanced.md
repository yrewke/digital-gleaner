Status: running

# Task 009: Settings, About and diagnostics, Advanced options

Read `TEAM.md`, `docs/CONTRACTS.md` sections 2 and 8, and the Settings, About and Advanced rows in `E:\Digital Shadow\VI\skills\digital-shadow-brand\library\GLEANER.md`. You are the Codex worker. Work in `packages/gleaner_ui/` and `app/lib/routes.dart` only.

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `flutter analyze` or any build. `flutter pub get` is allowed. Done means the code and tests are written and should pass in theory.

## Shared rules for screen tasks

- Screens live in `packages/gleaner_ui/lib/src/screens/`, one file per screen or sheet, built only from the brand kit (task 002) components and tokens. Match `design/index.html` (layout, spacing, texts) for that screen.
- Screens read services from `GleanerScope.of(context)` (task 005) and never import `gleaner_engine` or any yt-dlp detail. They talk to the `GleanerEngine` interface from `gleaner_core`.
- All visible text comes from `GStrings` (task 005); add missing keys in both `ar` and `en`. Digits are Western. Layout must work in RTL (Arabic, default) and LTR.
- Widget tests use `FakeGleanerEngine` from `package:gleaner_core/testing.dart`, `MemoryStore`, and pump each screen in Arabic RTL and English LTR, dark theme, phone size 360x760, with no exceptions or overflow.

## Do

1. `advanced_screen.dart` (design: Advanced options): rendered only from `engine.options` grouped by `OptionSection` in enum order. Widget per `OptionType`: toggle = `GToggle`, choice = option rows with a check, language = language picker (list of common BCP 47 tags with native names; empty = off), number = number field with `min`/`max`, text = text field. Label and hint from `opt.<id>.label`/`.hint`. An option with `platforms` shows them as a small hint and is disabled when the current video's platform is not in the set. An option with `sendsDataTo` shows a privacy note naming the host and needs a confirm dialog the first time it is turned on (store `sponsorBlockAllowed` style consent per option id in settings). No option id or flag is hard-coded in this screen. Returns the `Map<String, Object>` of non-default values; validates with `OptionSpec.accepts`.
2. `settings_screen.dart` (design: Settings): Text defaults (comment preset via the preset sheet; one switch "Original language only" bound to `GleanerSettings.originalLanguageOnly`, off by default, with a hint that English is also fetched for AI use when off; advanced defaults via the advanced screen), Appearance (theme dark/light, font mode mixed/plain/pixel, language Arabic/English), Save folder (shows path; on Windows a folder picker with `file_selector`, on Android show the app folder path only), yt-dlp section: current version from `engine.status()` (when `jsRuntimeOk` is false, show a warning line with `jsRuntimeProblem` and suggest "Check for update"), "Check for update" runs `engine.update()` and shows each `UpdateProgress` stage and the `UpdateFinished` outcome text (updated, up to date, rolled back with the kept version, failed).
3. `about_screen.dart` (design: About and diagnostics): logo lockup (basket + name), app version, yt-dlp version, the credit line "Built by Ahmed Modwi under IREWAK.", the app licence line "Free software under the GNU GPL version 3 or later" (Arabic: "برنامج حر بموجب رخصة جنو العمومية GPL الإصدار 3 أو أحدث") with a button that shows the full GPL text (bundle the repo root `LICENSE` as an asset of `app/` at `assets/LICENSE` and read it from there), a "Source code" line (placeholder string key `about.sourceUrl`, empty for now; hide the line while it is empty), a button that opens Flutter's `showLicensePage` for Dart package licences, privacy line (no telemetry, network only to the source platform), licences list: the font licence files in `packages/gleaner_ui/assets/fonts/licenses/` and the engine licences (yt-dlp Unlicense, QuickJS MIT, youtubedl-android, Python) from `GleanerServices.licenseTexts` (a `Map<String, String>` of name to text; add this field to `GleanerServices` in `scope.dart` and fill it in `app/lib/services.dart` from the asset files `packages/gleaner_engine/licenses/<file>` listed in that folder's `README.md` (yt-dlp, yt-dlp third-party, youtubedl-android, Python 3.12, QuickJS-ng), loaded with `rootBundle.loadString`), and a diagnostics block: engine status and the last 20 `GleanerError.detail` texts kept in memory, with a Copy button. No upload of any kind.

## Tests

- Advanced: given a fake engine with one spec of each `OptionType`, every widget renders and returns the right typed values; an option with `sendsDataTo` asks for confirmation; a platform-limited option is disabled for another platform.
- Settings: changing theme and font mode updates `SettingsController`; update flow shows the fake engine's stages and outcome.
- About: credit line and versions present; Copy diagnostics copies text.

## Done when

- Files and tests written. Committed on `main` with message `feat(ui): settings, about and diagnostics, advanced options`.

## Report

Short report: files, design differences, anything left undone.

Write the report in English (TEAM.md rule 8), not Arabic.
