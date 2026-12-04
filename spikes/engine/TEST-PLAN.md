# Engine spike test plan (P0-B)

Owner: engine engineer. Status 2026-12-04: Windows shell run done (results in `REPORT.md`). gleaner_engine unit tests pass (94). Spike app and real app not yet run on the phone.

Order on the phone: phase 1 (spike app, proves yt-dlp runs), then phase 2 (real app, proves the engine under phone conditions). One build at a time on the laptop.

## What the spike must prove

| # | Check | Pass when |
|---|---|---|
| 1 | yt-dlp starts | `--version` exits 0 and prints a date version |
| 2 | JS runtime | `-v` log shows a JS runtime (Windows: deno; Android: quickjs) and `[jsc:...] Solving JS challenges` with no "No supported JavaScript runtime" warning |
| 3 | YouTube info | `-J --skip-download` returns JSON with title, chapters, subtitle keys |
| 4 | Auto transcript | `en-orig` VTT file written, more than 100 cues |
| 5 | Comments | info JSON with 100 comments, first one pinned |
| 6 | TikTok info | `-J` returns title and uploader |
| 7 | Self-update | Android: library updater moves 2025.11.12 (bundled) to the latest stable; Windows: new exe downloaded, SHA-256 matches `SHA2-256SUMS`, swapped, old kept as `yt-dlp.prev.exe` |
| 8 | Smoke after update | YouTube info call still works with the updated yt-dlp |

The app in `android_app/` runs checks 1 to 8 in order with one button ("Run all"), logs each result and time, and writes `spike-results.json`.

## Android (real phone only, never the emulator)

Device: TECNO CAMON 19 Neo, Android 12, arm64, wireless ADB only.

1. Build (laptop or CI). Laptop: set `JAVA_HOME=C:\Program Files\Android\Android Studio\jbr`, then in `spikes/engine/android_app`:
   `flutter build apk --debug --target-platform android-arm64`
   Gradle heap is capped at 2 GB in `android/gradle.properties` for the weak laptop.
2. Connect: on the phone open Developer options > Wireless debugging > Pair device with pairing code. Ask Ahmed (through the manager) for the code and port.
   `adb pair <ip>:<pair-port> <code>` then `adb connect <ip>:<port>`.
3. Install: `adb install -r build/app/outputs/flutter-apk/app-debug.apk`.
4. In a second terminal: `adb logcat -s flutter` (every result line starts with `SPIKE`).
5. Open the app, keep the screen on (HiOS kills background apps), press "Run all". Expect several minutes.
6. Pull results: `adb exec-out run-as dev.irewak.engine_spike cat files/spike-out/spike-results.json > spike-results-android.json`.
7. Record APK size: `ls -l build/app/outputs/flutter-apk/app-debug.apk` and installed size from Settings > Apps.

Things to watch:
- `init` time on first start (unzips Python, about 30 MB).
- Whether the bundled yt-dlp 2025.11.12 still passes check 3 before the update (tells us how fast a stale build breaks).
- If YouTube fails with "Sign in to confirm you're not a bot" or format/PO token warnings: note the exact `-v` lines. Text calls do not need media formats, so missing formats are not a failure.
- Press "Run all" a second time without closing the app. Compare check 3 times between run 1 and run 2: the difference is the `--cache-dir` gain (warm player JS cache).
- In the logcat, look for any `ffmpeg` warning (the library passes `--ffmpeg-location` to a file that may not exist). Text-only calls should not need it; note any warning.

## Android phase 2: real app (`app/`, package `com.irewak.digital_gleaner`)

Build: take the CI artifact `app-arm64-v8a-debug.apk` (preferred), or in `app/` run `flutter build apk --debug --target-platform android-arm64`. Then `adb install -r build/app/outputs/flutter-apk/app-debug.apk`. Logs: `adb logcat -s flutter`.

| # | Step | Pass when |
|---|---|---|
| A1 | First start, then Settings or diagnostics: engine status | `ready: true`, version `2025.11.12` (bundled), `jsRuntimeOk: true`. Note first-start time (Python unpack). |
| A2 | Paste `https://www.youtube.com/watch?v=jNQXAC9IVRw`, probe, then reap with Light | Title, description, `en` transcript, comments, chapters arrive; progress shows comment counts. Record with a stopwatch: probe time, time to first comment count, time to done. Android has only QuickJS: expect 40 s or more per YouTube call (Windows laptop: 43-57 s with QuickJS, about 17 s with deno, D-027). Repeat the probe once to see the warm-cache time. |
| A3 | Paste a TikTok video link, reap | Title and description arrive; no transcript is not an error. |
| A4 | Cancel: start a reap of a video with 5k+ comments, press cancel after the comment counter starts | Reap ends within 5 s. Record the seconds. `adb shell run-as com.irewak.digital_gleaner ls cache/reaps` shows no `reap-*` folder. |
| A5 | Kill mid-reap: start the same reap, then `adb shell am force-stop com.irewak.digital_gleaner`. Reopen the app. | After reopen, `ls cache/reaps` (as in A4) is empty. `adb shell ps -A \| grep -i python` shows no python process left. The video is not marked reaped; reaping again works. |
| A6 | Update: run the engine update from the app | Moves to the latest stable, smoke test passes, status shows the new version and `previousVersion: bundled`. A2 again works. |
| A7 | Kill mid-update: roll back (diagnostics), start update, `am force-stop` during "installing". Reopen. | `adb shell run-as com.irewak.digital_gleaner ls files/gleaner_engine` shows no `pending` file. Status shows the version from before the update; A2 works. (Timing is hard; try twice, note if never hit.) |
| A8 | Background: start a long reap, switch to another app for 5 minutes, come back | Note only: did HiOS kill it? V1 queue is foreground-only, so a kill here is expected and must not corrupt anything (repeat the A5 checks). |
| A9 | Error mapping: reap a private video and a non-existent video id | Shown as unavailable, not as unknown. Copy the stderr from logcat into the notes if wording differs from `test/fixtures/stderr_samples.json`. |
| A10 | No-JS timing (needs task 013 in the APK: YouTube tries `player_skip=js` first, JS retry only when the result fails or is short). Reap with Light: `jNQXAC9IVRw`, `aircAruvnKk`, `kJQP7kiw5Fk`, twice each, stopwatch from Reap to done. | All three finish with title, description, chapters (aircAruvnKk: 12), `en` transcript and 100 comments. Compare with phase 1 check 3 (QuickJS path) and the laptop medians (Light reap total: no JS 21 s, deno 30 s, QuickJS 64 s). If a reap takes about twice its sibling's time, the JS retry probably ran: note which video. |
| A10 | Speed (D-028): if the engine speed task has landed, repeat A2 on the no-JS path (`--extractor-args youtube:player_skip=js`, or the engine's own switch for it) | Same title, description, `en` transcript and comments as A2. Record probe time and time to done next to the A2 times. Note any missing field or new warning. If captions are missing on the no-JS path, record it: that decides whether the phone keeps the JS path. |

## Windows

Shell checks (done, see `REPORT.md`): run from `spikes/engine/windows` with `bin/yt-dlp.exe`.

App run (Flutter, Process):
1. Download and verify the binary if `windows/bin` is empty:
   `curl -L -o bin/yt-dlp.exe https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe`
   `curl -L -o bin/SHA2-256SUMS https://github.com/yt-dlp/yt-dlp/releases/latest/download/SHA2-256SUMS`
   `grep ' yt-dlp.exe$' bin/SHA2-256SUMS | (cd bin && sha256sum -c -)`
2. In `spikes/engine/android_app`: `flutter run -d windows`, press "Run all".
3. Results: `spikes/engine/windows/out-app/spike-results.json`.
4. Repeat once with Deno removed from PATH to confirm the "no JS runtime" path still returns text (it did in the shell run).

## Failure rule

If check 3, 4 or 5 fails on either platform after the update in check 7, the spike fails: report to the manager and stop.
