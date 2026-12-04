# Engine spike report (P0-B)

Author: engine engineer. Dates: 2026-12-03 (Windows run), 2026-12-04 (Android code, design).

## Verdict so far

| Platform | Status |
|---|---|
| Windows | **Works.** yt-dlp 2026.11.23 from the official release, SHA-256 verified. YouTube info, chapters, manual and auto transcripts (VTT), top 100 comments and TikTok info all returned. |
| Android | **Code ready, not yet run.** Spike app in `android_app/` (Kotlin MethodChannel to youtubedl-android 0.18.1). Build and phone run are pending (tonight's mode: no builds, no phone). Steps in `TEST-PLAN.md`. Spike is not passed until this runs on the TECNO phone. |

## Windows results (shell, 2026-12-03, weak laptop, home connection)

| Call | Result | Time |
|---|---|---|
| `--version` (onefile `yt-dlp.exe`) | `2026.11.23` | 9.1 s (PyInstaller unpack + Defender scan on every start) |
| `--version` (onedir `yt-dlp_win.zip`) | same | 4.3 to 6.9 s |
| `-J --skip-download` YouTube, Deno on PATH | title, 3 chapters, subs `de,en`, 95 KB JSON, no warnings | 31.4 s |
| same, no JS runtime | same text fields; warning "No supported JavaScript runtime"; formats reduced | 13.9 s |
| auto transcript `--write-auto-subs --sub-langs en-orig --sub-format vtt` | 175 KB VTT with word timing tags and rolling duplicate lines | 58.4 s |
| `--write-comments` `max_comments=100,all,100,0;comment_sort=top` | 100 comments, first pinned, with likes, parent `root`, timestamp | 25.0 s |
| TikTok `-J` | title, description, uploader, comment and like counts | 27.5 s |

Sizes: `yt-dlp.exe` 23.6 MB. `yt-dlp_win.zip` 23 MB, 40 MB unpacked.

### What YouTube needs now (yt-dlp 2026.11.23)

- yt-dlp solves YouTube's JS challenges with an external JS runtime. Only Deno is enabled by default; others (`quickjs`, `node`, `bun`) need `--js-runtimes NAME:PATH`. The solver scripts (`yt_dlp_ejs` 0.8.0) are bundled inside the official binaries, so no network fetch of solver code is needed.
- With Deno, yt-dlp used the `tv` player JS and logged `Solving JS challenges using deno`. PO token providers: none, and none were needed for these text calls.
- Without any JS runtime, text extraction still worked today, but yt-dlp calls this path deprecated. We must not rely on it.

## Android findings (research, 2026-12-04)

- Latest library: `io.github.junkfood02.youtubedl-android:library:0.18.1` (Maven Central, 2025-11-16). Bundles Python 3.12.11 and yt-dlp 2025.11.12.
- 0.18.1 bundles QuickJS (`libqjs.so` per ABI) and adds `--js-runtimes quickjs:<nativeLibDir>/libqjs.so` to every call. This answers the JS runtime question on Android: the library handles it, no Deno needed. PO token: no provider bundled; same as Windows, not needed for text calls today.
- The library always adds `--ffmpeg-location <libffmpeg.so>`. We do not include the ffmpeg module (text only); the flag points to a missing file and only matters for post-processing, which we never use. To confirm on the phone.
- The library adds `--no-cache-dir` unless we pass `--cache-dir`. We should pass `--cache-dir <cacheDir>/yt-dlp` so the solved player JS is cached between calls.
- The library's updater (`updateYoutubeDL`) downloads the `yt-dlp` zipapp from the GitHub release API. It does **not** check `SHA2-256SUMS`, deletes the old version before copying the new one, and has no smoke test or rollback. We should not use it as is (see design).
- `execute` throws `YoutubeDLException` (stderr in the message) on any non-zero exit, and buffers all stdout in memory. Progress lines need our own stderr streaming.
- Needs `minSdk 24`, `extractNativeLibs=true` (`jniLibs.useLegacyPackaging = true`).

## Risks

1. **Python on Android is frozen** at the library's 3.12.11. yt-dlp drops old Python versions over time (it requires 3.10+ today). When yt-dlp drops 3.12, runtime updates stop working until we ship a new library build. Mitigation: smoke test catches it and keeps the old version; watch yt-dlp's deprecation notices; the library is maintained (last release 2025-11) but slowly.
2. **No JS runtime on user Windows PCs.** Deno is on this laptop only. Proposal: ship QuickJS for Windows (`qjs.exe`, about 1 to 2 MB) next to yt-dlp and pass `--js-runtimes quickjs:<path>`, same as Android. Needs a decision (bundle size, its own update and hash check).
3. **Rate limits.** One run hit `HTTP Error 429` because `--sub-langs en.*` also fetched a machine-translated track (`en-de`). The engine must request exact language codes only, and treat 429 as `rateLimited`.
4. **Slow calls.** 14 to 60 s per call on this laptop. Comments and transcripts in one yt-dlp run share one info fetch, so `reap` should be one process, not one per stage.
5. **Process start cost on Windows.** Onefile exe unpacks on every start (9 s here). Proposal: use the onedir `yt-dlp_win.zip` build, unpacked once per version.
6. **HiOS kills background work.** Long reaps must run while the app is in front, as the queue already assumes.
7. **Auto-caption VTT is noisy**: inline word timing tags and rolling duplicate cues. Core's `parseVtt` must remove both (task 003 already says so). The sample file from this run is a good test fixture.

## Proposed `gleaner_engine` design

The interface `GleanerEngine` lives in `gleaner_core` (manager decision, 2026-12-03). `gleaner_engine` implements it:

```
lib/
  gleaner_engine.dart          exports YtDlpEngine, createEngine(), registry; re-exports GleanerEngine
  src/engine.dart              YtDlpEngine implements GleanerEngine (composes the parts below)
  src/runner.dart              YtDlpRunner interface: start(args) -> RunHandle {stderr lines, exit, stdout, kill()}
  src/desktop_runner.dart      Process.start on the active yt-dlp install
  src/android_runner.dart      MethodChannel + EventChannel to the Kotlin plugin
  src/args.dart                pure: ReapRequest/ListRequest/probe -> yt-dlp args (the only flag builder)
  src/parse.dart               pure: yt-dlp info JSON + subtitle files -> core models (uses parseVtt, buildCommentTree)
  src/errors.dart              pure: exit code + stderr -> GleanerError
  src/progress.dart            pure: stderr line -> ReapProgress
  src/registry.dart            List<OptionEntry> (chapters, translate_to, live_chat, sponsorblock)
  src/archive.dart             reaped ids file for skipReaped
  src/updater.dart             one updater for both platforms (below)
android/  Kotlin: init, run(id, args), kill(id), paths; stderr lines over an EventChannel
```

Rules:
- Dart owns everything except starting the process. Kotlin only runs yt-dlp through the library with arguments it is given and streams stderr lines. So a yt-dlp change touches Dart files in this package only.
- JSON only: `-J` for probe and list, `--write-info-json` plus subtitle files for reap, all written to a per-reap temp folder that is deleted afterwards (also on cancel).
- Every call gets `--ignore-config --no-progress --cache-dir <app cache>/yt-dlp`, and on Windows `--js-runtimes quickjs:<path>` once QuickJS ships.
- Cancel kills the process (`Process.kill` on desktop, library `destroyProcessById` on Android) and deletes the temp folder.

### Updater with rollback (same Dart code on both platforms)

1. Check `https://api.github.com/repos/yt-dlp/yt-dlp/releases/latest`; compare `tag_name` with the active version.
2. Download the asset (`yt-dlp` zipapp on Android, `yt-dlp_win.zip` on Windows) and `SHA2-256SUMS`; verify SHA-256. Mismatch: stop, keep the active version.
3. Install side by side in `versions/<tag>/`. The active install is a small `state.json`: `{active, previous, lastChecked, lastSmokeTestOk}`.
4. Smoke test the new version: `--version` must print the tag, then one cheap YouTube `-J --skip-download` call on a fixed known video must parse to a title.
5. Pass: `previous = active`, `active = new`, delete older versions. Fail: keep the active version, delete the new one, report `UpdateOutcome.rolledBack` with detail.
6. A later failure at use time (`engineBroken`) offers "roll back to previous" from diagnostics.

On Android the library always runs the file at `noBackupFilesDir/youtubedl-android/yt-dlp/yt-dlp`. The updater copies the chosen version into that path (and keeps the previous copy in `versions/`), so we use the library's runtime but not its updater.

## Files

- `android_app/`: spike Flutter app (Android and Windows). `lib/main.dart` runs all checks; `android/app/src/main/kotlin/.../MainActivity.kt` is the bridge.
- `windows/`: shell spike; `bin/` and `out/` are local only (git-ignored).
- `TEST-PLAN.md`: how to run the remaining checks.
