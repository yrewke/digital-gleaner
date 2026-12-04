Status: ready

# Task 011: hold the queue in the background, keep the screen awake while reaping

Read `TEAM.md` and `docs/DECISIONS-LOG.md` entry D-020. You are the Codex worker. Work only in `app/` and `packages/gleaner_ui/` (strings and the queue screen notice).

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `flutter analyze` or any build. `flutter pub get` is allowed. Done means the code and tests are written and should pass in theory.

## Do

1. `app/lib/queue_lifecycle.dart`: `QueueLifecycle` widget (wraps the app below `GleanerScope`) with a `WidgetsBindingObserver`:
   - On `AppLifecycleState.resumed`: `queue.setHeld(false)`.
   - On `hidden`, `paused` or `detached`: `queue.setHeld(true)`. The active reap may finish; no new item starts. (`setHeld` already exists in `ReapQueue`; it is not persisted, so a restart never leaves the queue held.)
   - `inactive` changes nothing (it fires for the share sheet and system dialogs).
2. Keep awake: add `wakelock_plus` (latest; BSD-3-Clause licence, check it in its pubspec and write it in your report). Enable the wakelock only while the app is resumed AND the queue has a running item (`QueueSnapshot.runningIndex != null`) or waiting items that are not held; disable it otherwise and on dispose. No permission prompt is involved; do not request any permission.
3. Wire `QueueLifecycle` in `app/lib/main.dart` around the app content.
4. Strings in `packages/gleaner_ui/lib/src/strings.dart`, both `ar` and `en`: `queue.keepOpen` = Arabic "يعمل الحصاد والتطبيق مفتوح. إن غادرت التطبيق يتوقف بعد الفيديو الحالي ويكمل عند عودتك." / English "Reaping runs while the app is open. If you leave, it stops after the current video and continues when you come back." Show it as a small note (`.status` style secondary text) at the top of the queue screen (`packages/gleaner_ui/lib/src/screens/queue_screen.dart`) and under the progress on the video page while a reap is queued or running.
5. Collection page (`collection_screen.dart`): today the "latest 50" chip sets `_limit = null`, which lists a whole channel at once. Change it: chip on = 50; chip off = 500; "load more" adds the current page size. Every `ListRequest` must have a non-null `limit`.
6. Queue screen: after a restart, done items have no `Reap` in memory (only the status is persisted). For such an item, tapping opens the result from `ReapHistory` if the history entry has a saved path, otherwise the item shows the done state without a tap action (no crash, no empty result screen).

## Tests

- `app/test/queue_lifecycle_test.dart`: with a fake queue wrapper or the real `ReapQueue` on `FakeGleanerEngine` and `MemoryStore`, sending lifecycle states through `tester.binding.handleAppLifecycleStateChanged` holds on `paused`/`hidden`, releases on `resumed`, and ignores `inactive`. Inject the wakelock calls behind a small interface so the test can record enable/disable without the plugin.
- Strings test still finds every key in both languages.

## Do not

- No foreground service, no WorkManager, no notification, no battery-exemption prompt. Background reaping is a later version (GLEANER.md).

## Done when

- Files and tests written. Committed on `main` with message `feat(app): hold the queue in the background and keep the screen awake while reaping`.

## Report

Short report in English (TEAM.md rule 8): files, the wakelock_plus version and licence, anything left undone.
