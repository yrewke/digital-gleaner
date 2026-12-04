Status: ready

# Task 012: build export bytes off the UI thread

Read `TEAM.md`. You are the Codex worker. Work only in `packages/gleaner_ui/lib/src/screens/export_sheet.dart` and its tests.

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `flutter analyze` or any build. Done means the code and tests are written and should pass in theory.

## Problem

`export_sheet.dart` builds JSON, Markdown and CSV for the whole pack synchronously when the sheet opens (`late final` fields). A Full-preset reap can hold tens of thousands of comments, so opening the sheet can freeze the UI for seconds on the phone.

## Do

1. Build all three outputs in one background isolate with `Isolate.run` (the exporter and models are pure Dart in `gleaner_core`). Return the three byte lists plus the Markdown text.
2. While building, show the format buttons disabled with a `PixelBasketLoop` and no sizes; when done, show sizes and enable the buttons. If building fails, show `export.failed`.
3. Keep the current save, copy and history behaviour unchanged.
4. Do not start the isolate again on rebuilds; start it once in `initState`.

## Tests

- The sheet first shows the loading state, then sizes after `pumpAndSettle` (use `tester.runAsync` around the isolate work if needed).
- Save and Copy still call the recording `ExportSink` with the same bytes and text as before.

## Done when

- Code and tests written. Committed on `main` with message `perf(ui): build export bytes in a background isolate`.

## Report

Short report in English (TEAM.md rule 8).
