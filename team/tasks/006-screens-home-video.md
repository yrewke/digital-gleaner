Status: ready

# Task 006: Home, share sheet, video page, comment preset sheet

Read `TEAM.md`, `docs/CONTRACTS.md` sections 2, 3 and 6, and `E:\Digital Shadow\VI\skills\digital-shadow-brand\library\GLEANER.md` (screens and behaviour rules). You are the Codex worker. Work in `packages/gleaner_ui/` and `app/lib/routes.dart` only.

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `flutter analyze` or any build. `flutter pub get` is allowed. Done means the code and tests are written and should pass in theory.

## Shared rules for screen tasks

- Screens live in `packages/gleaner_ui/lib/src/screens/`, one file per screen or sheet, built only from the brand kit (task 002) components and tokens. Match `design/index.html` (layout, spacing, texts) for that screen.
- Screens read services from `GleanerScope.of(context)` (task 005) and never import `gleaner_engine` or any yt-dlp detail. They talk to the `GleanerEngine` interface from `gleaner_core`.
- All visible text comes from `GStrings` (task 005); add missing keys in both `ar` and `en`. Digits are Western. Layout must work in RTL (Arabic, default) and LTR.
- Widget tests use `FakeGleanerEngine` from `package:gleaner_core/testing.dart`, `MemoryStore`, and pump each screen in Arabic RTL and English LTR, dark theme, phone size 360x760, with no exceptions or overflow.

## Do

1. `home_screen.dart` (design: Home): header with `PixelBasket` and app name (always pixel face), paste field, clipboard link card (reads the clipboard once on resume, shows the card only if `extractUrl` finds a link; never reads it in the background), queue row while the queue runs (`PixelBasketLoop`, count, opens `/queue`), recent reaps from `ReapHistory` (open `/result`). Submitting a link first calls `engine.quickSummary(url)`: when it returns a summary, show the video card at once (thumbnail, empty title shown as a skeleton line) with a `PixelBasketLoop`, then calls `engine.probe`: `VideoProbe` opens `/video`, `CollectionProbe` opens `/collection`. Errors show the `err.<code>` text inline.
2. `video_screen.dart` (design: Video page): thumbnail (`GThumb`, network image, not cached to disk beyond Flutter's memory cache), title, channel, views; comment preset chips (none, Light, Standard, Full) defaulting to `settings.defaultReap.preset`; "Advanced options" row opens `/advanced` and returns the chosen `advanced` map; Reap button. Reap runs through `ReapQueue.add` so pacing rules apply; the page shows live progress from the queue item: `GStages` per `ReapStage` the request needs (do not assume stage order: mark stages done as events arrive, CONTRACTS.md section 6), `PixelBasketProgress`, comment count when known; on done it opens `/result`; on failure shows the error text and Retry.
3. `share_sheet.dart` (design: Share sheet): the same options as the video page in a `GSheet`, for links arriving by share intent. Probe first; for a collection link show one line and a button that opens `/collection`.
4. `comment_preset_sheet.dart` (design: Comment preset): presets with their limits from `CommentPreset`, and Custom with two number fields (top comments, replies per comment; empty = all). Returns a `ReapSettings`.
5. Wire the routes in `app/lib/routes.dart` and the share intake from task 005 to the share sheet.

## Tests

- Home: pasting the fake video link opens the video page; the fake collection link opens the collection route; an error from the fake engine shows `err.unavailable` text.
- Video page: preset chip changes the queued `ReapSettings`; progress stages advance with the fake engine's events; done navigates to `/result`.
- Preset sheet: Custom with empty fields gives null limits.

## Done when

- Files and tests written. Committed on `main` with message `feat(ui): home, share sheet, video page, comment preset sheet`.

## Report

Short report: files, design differences you chose and why, anything left undone.

Write the report in English (TEAM.md rule 8), not Arabic.
