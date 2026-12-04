# Engine spike test plan (P0-B)

Owner: engine engineer. Status 2026-12-04: Windows shell run done (results in `REPORT.md`). Spike app code written; app not yet built or run on either platform (tonight's mode: no builds, no phone).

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
