Status: ready

# Task 008: Result screen and export sheet

Read `TEAM.md` and `docs/CONTRACTS.md` sections 4 and 5. You are the Codex worker. Work in `packages/gleaner_ui/` and `app/lib/routes.dart` only.

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `flutter analyze` or any build. `flutter pub get` is allowed. Done means the code and tests are written and should pass in theory.

## Shared rules for screen tasks

- Screens live in `packages/gleaner_ui/lib/src/screens/`, one file per screen or sheet, built only from the brand kit (task 002) components and tokens. Match `design/index.html` (layout, spacing, texts) for that screen.
- Screens read services from `GleanerScope.of(context)` (task 005) and never import `gleaner_engine` or any yt-dlp detail. They talk to the `GleanerEngine` interface from `gleaner_core`.
- All visible text comes from `GStrings` (task 005); add missing keys in both `ar` and `en`. Digits are Western. Layout must work in RTL (Arabic, default) and LTR.
- Widget tests use `FakeGleanerEngine` from `package:gleaner_core/testing.dart`, `MemoryStore`, and pump each screen in Arabic RTL and English LTR, dark theme, phone size 360x760, with no exceptions or overflow.

## Do

1. `result_screen.dart` (design: Result): header with title; tabs Overview, Transcript, Comments. Overview: thumbnail, channel, views, likes, upload date, description (selectable), chapters, warnings as `warn.<code>` text. Transcript: language picker when there are several, rows of time (pixel face, LTR) and text (`.tline`/`.ts` styles), text direction per line from its content. Comments: count line ("1,000 of 6,412" when known), comments with author, likes, date; replies indented (`.cmt.reply`). Use lazy lists (`ListView.builder`) for long transcripts and comment lists. Export button opens the export sheet.
2. `export_sheet.dart` (design: Export sheet): JSON (for AI and code), MD (for reading), CSV (one table), Copy (to clipboard, Markdown text). Shows the size of each format. Builds a `Pack` from the reap(s) and uses `GleanerPackExporter` from core; saves through `ExportSink.save` with `fileName`, then shows the saved path; records the path in `ReapHistory`.
3. The result screen also accepts a list of reaps (from the queue) and then exports them as one pack.

## Tests

- Result: three tabs render with `sampleReap()`; transcript language switch; replies indented under their parent.
- Export: each format calls `ExportSink.save` with the expected file name extension and bytes from the exporter (use a recording fake sink); Copy calls `copyText` with the Markdown.

## Done when

- Files and tests written. Committed on `main` with message `feat(ui): result screen and export sheet`.

## Report

Short report: files, design differences, anything left undone.

Write the report in English (TEAM.md rule 8), not Arabic.
