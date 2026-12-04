Status: ready

# Task 007: Collection page and Queue screen

Read `TEAM.md`, `docs/CONTRACTS.md` sections 2, 3 and 7, and the Collection and Queue rows in `E:\Digital Shadow\VI\skills\digital-shadow-brand\library\GLEANER.md`. You are the Codex worker. Work in `packages/gleaner_ui/` and `app/lib/routes.dart` only.

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `flutter analyze` or any build. `flutter pub get` is allowed. Done means the code and tests are written and should pass in theory.

## Shared rules for screen tasks

- Screens live in `packages/gleaner_ui/lib/src/screens/`, one file per screen or sheet, built only from the brand kit (task 002) components and tokens. Match `design/index.html` (layout, spacing, texts) for that screen.
- Screens read services from `GleanerScope.of(context)` (task 005) and never import `gleaner_engine` or any yt-dlp detail. They talk to the `GleanerEngine` interface from `gleaner_core`.
- All visible text comes from `GStrings` (task 005); add missing keys in both `ar` and `en`. Digits are Western. Layout must work in RTL (Arabic, default) and LTR.
- Widget tests use `FakeGleanerEngine` from `package:gleaner_core/testing.dart`, `MemoryStore`, and pump each screen in Arabic RTL and English LTR, dark theme, phone size 360x760, with no exceptions or overflow.

## Do

1. `collection_screen.dart` (design: Collection page): title and kind; tabs from `CollectionPage.availableTabs` (Videos, Shorts, Live); filter chips: latest 50 (default on), since date (date picker), longer than (duration choice), skip already reaped (default on); each change calls `engine.list(ListRequest(...))`. List rows with checkbox, thumbnail, title, duration; select all; "Reap N videos" button adds the selected videos to `ReapQueue` with `settings.defaultReap` and opens `/queue`. Show `hasMore` as a "load more" row that raises `limit` by 50.
2. `queue_screen.dart` (design: Queue, foreground): status header with `PixelBasketLoop`, "n/m · running while the app is open", pause/resume button, list of items with state (waiting, running with `GStages`, done, failed with Retry, paused by rate limit with the time it resumes), "Clear ready" action. Tapping a done item opens `/result` with its `Reap`. Everything from `ReapQueue.changes`.
3. Keep the screen awake is not needed. The queue only runs while the app is open (no background work in V1).

## Tests

- Collection: tab switch calls `list` with the new tab; select two and tap Reap adds two queue items; skip-reaped chip toggles `skipReaped`.
- Queue: items show waiting/running/done in order with the fake engine and fake waits; Retry on a failed item re-queues it; Clear ready removes done items.

## Done when

- Files and tests written. Committed on `main` with message `feat(ui): collection page and queue screen`.

## Report

Short report: files, design differences, anything left undone.

Write the report in English (TEAM.md rule 8), not Arabic.
