Status: ready

# Task 005: strings, service scope and app shell

Read `TEAM.md` and `docs/CONTRACTS.md` section 1. You are the Codex worker. Work in `packages/gleaner_ui/` and `app/` only. Tasks 002 to 004 are done.

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `flutter analyze` or any build. `flutter pub get` is allowed. Done means the code and tests are written and should pass in theory.

## Do

1. `packages/gleaner_ui/pubspec.yaml`: add `gleaner_core` by path. Remove gleaner_ui's own `FontMode` enum and use `FontMode` and `ThemeChoice` from `gleaner_core` in `GleanerTheme.build`; update the task 002 tests to match.
2. `lib/src/strings.dart`: `GStrings` with Arabic and English maps. Copy every key and text from the `ar:` and `en:` dictionaries in `design/index.html` (about line 222 to 300), keeping the same keys. Add keys `opt.chapters.label`, `opt.translate_to.label`, `opt.live_chat.label`, `opt.live_chat.hint`, `opt.sponsorblock.label`, `opt.sponsorblock.hint` (texts from the design's `chap`, `trl`, `chat`, `chatS`, `sb`, `sbS`) and one key per `ErrorCode` (`err.<name>`) and `WarningCode` (`warn.<name>`) with plain Arabic and English text. `GStrings.of(context)` picks by locale; `t(key)` returns the key itself if missing (never throws). A `GStrings.formatNumber` and `formatDuration` with Western digits.
3. `lib/src/scope.dart`: `GleanerServices` (engine, settings controller, queue, history, `ExportSink`) and `GleanerScope` InheritedWidget with `of(context)`. `abstract interface class ExportSink { Future<String> save(String fileName, List<int> bytes); Future<void> copyText(String text); }` (returns the saved path).
4. `app/`: `main.dart` builds the services and runs `DigitalGleanerApp`: `MaterialApp` with `GleanerTheme.build` from settings, locale `ar`/`en` with RTL/LTR, `flutter_localizations` delegates, home = `HomeScreen` (placeholder `Scaffold` until task 006; keep the route table in `app/lib/routes.dart`: `/`, `/video`, `/collection`, `/queue`, `/result`, `/settings`, `/about`, `/advanced`). Use `FakeGleanerEngine` behind a single line in `app/lib/services.dart` marked `// TODO(engine): swap for the real engine`; the engine engineer replaces it.
5. `app/lib/prefs_store.dart`: `KeyValueStore` on `shared_preferences`. `app/lib/file_export_sink.dart`: `ExportSink` writing to `settings.saveFolder` or `getApplicationDocumentsDirectory()/Digital Gleaner` (`path_provider`), clipboard via `Clipboard.setData`.
6. Android share intent: in `app/android/app/src/main/AndroidManifest.xml` add an `ACTION_SEND` `text/plain` intent filter. Use the `receive_sharing_intent` package (latest) in `app/lib/share_intake.dart`: shared text goes through `extractUrl` and opens the share sheet route (task 006 builds the sheet; for now push `/video` with the URL).
7. Window title on Windows: `Digital Gleaner`.

## Tests

- `packages/gleaner_ui/test/strings_test.dart`: every key in `ar` exists in `en` and the reverse; all option, error and warning keys exist.
- `app/test/app_test.dart`: app builds with fake services in Arabic RTL and English LTR.

## Done when

- Files and tests written. Committed on `main` with message `feat(app): strings, service scope, app shell and share intent`.

## Report

Short report: files, packages added with versions, anything left undone.

Write the report in English (TEAM.md rule 8), not Arabic.
