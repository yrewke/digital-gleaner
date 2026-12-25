# gleaner_engine

The only package that talks to the readers: yt-dlp, and the TikTok reader for TikTok videos (D-039). It implements `GleanerEngine` (defined in `gleaner_core`) for Android and Windows. Design and spike evidence: `spikes/engine/REPORT.md`.

## Layout

| File | Role | Platform |
|---|---|---|
| `lib/src/engine.dart` | `YtDlpEngine`: probe, list, reap, status, update, rollBack | pure |
| `lib/src/args.dart` | every yt-dlp argument | pure |
| `lib/src/plan.dart` | exact subtitle tracks to fetch (never wildcards) | pure |
| `lib/src/parse.dart` | yt-dlp JSON to core models | pure |
| `lib/src/errors.dart` | yt-dlp failure text to `GleanerError` | pure |
| `lib/src/progress.dart` | comment progress from output lines | pure |
| `lib/src/registry.dart` | advanced option entries | pure |
| `lib/src/reader.dart` | TikTok reader: arguments, its JSON to core models | pure |
| `lib/src/updater.dart` | download, SHA-256 check, install, smoke test, rollback | dart:io |
| `lib/src/desktop.dart` | `Process` runner, Windows install target (`yt-dlp_win.zip`) | dart:io |
| `lib/src/python.dart` | install target for Python code: yt-dlp on Android, the reader everywhere | dart:io |
| `lib/src/android.dart` | channel runner | Flutter |
| `lib/src/create.dart` | `createEngine()` wiring for `app/` | Flutter |
| `android/.../GleanerEnginePlugin.kt`, `PythonRuns.kt`, `PythonService.kt` | start, stream and kill Python runs in two service processes (Chaquopy); nothing else | Android |
| `python/` | the reader, its comment refill, the desktop start module, the unpacker | Python |
| `third_party/tiktok-scraper/` | vendored, unchanged; see its README | Python |
| `tool/` | assembles the Windows engine folder and the reader's release zip | build |

## How a reap runs

1. Extraction run: `--skip-download --write-info-json` with `--write-comments` when comments are wanted, plus registry flags. Writes `r.info.json` in a temp folder.
2. The planner reads the info JSON and picks exact track keys (`en`, `ar-orig`, `live_chat`, ...).
3. Subtitle run: `--load-info-json r.info.json --write-subs --write-auto-subs --sub-langs ^key$,...`. No second extraction.
4. Parse files into a `Reap`, record the id in `reaped.txt`, delete the temp folder.

Progress stages arrive as `info`, `comments` (counts), `description`, `transcript`, `liveChat`, `extras`, `done`. Comments come before transcripts because yt-dlp fetches them in the extraction run.

## App requirements

- Android: `minSdk 24`, and `packaging { jniLibs { useLegacyPackaging = true } }` in the app module. QuickJS runs from `nativeLibraryDir`, so native libs must be extracted. The build machine needs Python 3.13. Only arm64 is built.
- Windows: `tool/fetch_windows_bins.dart` builds the engine folder, with the reader and its Python in `reader/`. Ship `yt-dlp_win.zip` unpacked in the app folder with `qjs.exe` (QuickJS-ng, pinned in `lib/src/quickjs.dart`) beside `yt-dlp.exe`. Call `createEngine(bundledYtDlp: ..., dataDir: <app support folder>)`. `qjs.exe` is checked against the pinned hash on start, with no network (privacy rule). If it is missing or changed, the engine runs without a JS runtime (`YtDlpEngine.jsRuntimeOk` false) until the user runs update(), which fetches and verifies the pinned build. With a verified copy, every call gets `--js-runtimes quickjs:<path>`.
- Licences: `licenses/` (package asset) holds the texts for the About screen; see `licenses/README.md`.

## Known risk

Android's Python and curl_cffi are fixed by the app build. When yt-dlp drops Python 3.13 or needs a newer curl_cffi, runtime updates fail the smoke test and roll back to the kept version until the app is updated.

## Tests

`flutter test` in this folder, and `python -m unittest discover -s test/python` for the reader (invented data, no network). CI also runs `app/integration_test/android_engine_main.dart` on an emulator. All tests run without a phone, network or yt-dlp: a fake runner plays yt-dlp, and fixtures in `test/fixtures/` are trimmed from real yt-dlp 2026.11.23 output.
