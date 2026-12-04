Status: ready

# Task 004: foreground queue, settings and history in gleaner_core

Read `TEAM.md`, then `docs/CONTRACTS.md` sections 3, 6 and 7. You are the Codex worker. Work only in `packages/gleaner_core/`. Task 003 is done: use its models and `lib/testing.dart`.

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `flutter analyze` or any build. `flutter pub get` is allowed. Done means the code and tests are written and should pass in theory.

## Do

1. `lib/src/store.dart`: `abstract interface class KeyValueStore { Future<String?> read(String key); Future<void> write(String key, String value); Future<void> delete(String key); }` and `MemoryStore` (in-memory, for tests). The app supplies a shared_preferences version later.
2. `lib/src/settings.dart`: `GleanerSettings` (immutable, `copyWith`, JSON round trip): `defaultReap` (`ReapSettings`), `theme` (`enum ThemeChoice { dark, light }`), `fontMode` (`enum FontMode { mixed, plain, pixel }`, defined here; task 005 makes gleaner_ui use this one), `locale` (`ar` default, `en`), `saveFolder` (String?, null = app documents), `sponsorBlockAllowed` (false). `defaultReap.transcriptLangs` defaults to `ReapSettings.defaultTranscriptLangs` (`['orig', 'en']`); add a getter `originalLanguageOnly` (true when it equals `ReapSettings.originalOnlyTranscriptLangs`) and `copyWith(originalLanguageOnly: bool)` that switches between the two lists. `SettingsController` (plain Dart, no Flutter types): `Stream<GleanerSettings> changes`, `GleanerSettings current`, `Future<void> load()`, `Future<void> update(GleanerSettings)`, persisted under key `settings.v1`.
3. `lib/src/history.dart`: `ReapHistory`: recent reaps (newest first, max 200) of `HistoryEntry(videoSummary, reapedAt, savedPaths)`, persisted under `history.v1`; `contains(videoId)`.
4. `lib/src/queue.dart`: `ReapQueue` per CONTRACTS.md section 7. Constructor takes `GleanerEngine engine`, `KeyValueStore store`, `DateTime Function() now`, `Future<void> Function(Duration) wait` and `Random random` (all injectable for tests). Items: `QueueItem(id, video, settings, status, progress, error, reap)` with `QueueStatus { waiting, running, done, failed, paused }`. API: `add(VideoSummary, ReapSettings)`, `addAll`, `pause()`, `resume()`, `retry(id)`, `remove(id)`, `clearDone()`, `Stream<QueueSnapshot> changes`, `QueueSnapshot current` (items, running index, counts, `pausedUntil` per platform). Rules: one reap at a time in order; random 5 to 10 s wait between items on the same platform; on `rateLimited` pause that platform 1, 2, 4, 8 ... minutes capped at 60 (or `retryAfter`) and retry the same item; on `network` retry up to 3 times with the same backoff; on `engineBroken` pause the whole queue; other errors mark the item failed and continue. Done items keep their `Reap` in memory only; the persisted state (`queue.v1`) keeps items and statuses, and a `running` item restored after restart becomes `waiting`.
5. Export all from `gleaner_core.dart`.

## Tests

- `settings_test.dart`: defaults, JSON round trip, persistence through `MemoryStore`.
- `history_test.dart`: order, cap 200, `contains`.
- `queue_test.dart` with `FakeGleanerEngine`, a fake clock and a recording `wait`: order kept; waits between items are 5 to 10 s; rate-limit backoff sequence 1, 2, 4 minutes then success; network retry limit; engineBroken pauses all; pause/resume; retry of a failed item; clearDone; restore after restart turns running into waiting.

## Do not

- No Flutter dependency, no `dart:io`. Do not touch other packages.

## Done when

- Files and tests written. Committed on `main` with message `feat(core): foreground queue, settings and history`.

## Report

Short report: files, decisions you made where this task was not exact, anything left undone.

Write the report in English (TEAM.md rule 8), not Arabic.
