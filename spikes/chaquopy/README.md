# Spike: Chaquopy instead of youtubedl-android

Question: can Digital Gleaner run the newest yt-dlp and a TikTok reader inside the app process with Chaquopy, on the owner's Android 12 arm64 phone?

**Answer so far (2026-12-25):** everything loads and runs on an Android 12 emulator in CI, including `curl_cffi` with 47 impersonate targets and the TikTok reader. The phone run is still to be done. YouTube subtitles on Android are not proven yet, because YouTube blocks the CI runner's address.

## What the app does

One screen, own application id (`com.irewak.gleaner_spike.chaquopy`), arm64 only, installs beside Gleaner. "Run all" runs six steps in the background. Each step reports PASS or FAIL, elapsed ms and full tracebacks. "Copy report" puts the whole report on the clipboard. The report is saved after every step, so a native crash still leaves a report on the next start.

Step 6 was added later: 300 `curl_cffi` requests to a server inside the app, with no outside traffic, to look for native crashes.

Text only: no media is requested. `check_formats` is off because yt-dlp otherwise probes TikTok formats by fetching media bytes. The real engine should pass `--no-check-formats` for the same reason.

To compare cold and loaded speed on the phone: close the app fully, open it, press Run all, copy the report; then press Run all again without closing and copy the second report.

## Versions in the APK

| Part | Version |
|---|---|
| Chaquopy / Python | 17.2.0 / 3.14.8 |
| yt-dlp / yt-dlp-ejs | 2026.12.12 / 0.9.0 (newest on PyPI at build time) |
| curl_cffi | 0.17.1 (pinned: yt-dlp accepts versions below 0.18) |
| cffi | 2.1.1, built by our CI |
| TikTok reader | omkarcloud/tiktok-scraper at `127209e`, unmodified subset in `third_party/` |

APK: 38.7 MB (38,687,497 bytes) (debug build). Native libraries are stored uncompressed.

The reader is MIT (`third_party/tiktok-scraper/LICENSE`); its `signer.py` comes from Evil0ctal/Douyin_TikTok_Download_API under Apache-2.0, as its header says. We call its functions directly. There is no HTTP server, so `bottle`, `cheroot` and `marshmallow` are not needed.

## The cffi conflict

`curl_cffi` 0.17.1 requires `cffi>=2.1.1`. PyPI has no Android wheel for it and Chaquopy's repository stops at 1.17.1.

| Route | Result on the emulator |
|---|---|
| cffi 2.1.1 built with cibuildwheel 4.4.0, static libffi 3.4.4, Python 3.14 | Works. Build takes about 30 s. **Used in the APK to install.** |
| Chaquopy's cffi 1.17.1, pin bypassed with `--no-deps`, Python 3.13 | Works too, once `chaquopy-libffi` is listed. Without it: `dlopen failed: library "libffi.so" not found`. |
| Python 3.15, curl_cffi betas | Not tried; no need. |

Setting `CFLAGS` for cibuildwheel does not work, because it overwrites them. `PKG_CONFIG_PATH` does.

## Results

Laptop: Windows, Python 3.14, home connection, same Python code. Emulator: Android 12 x86_64 in GitHub Actions, translating the arm64 libraries, data-centre address. Emulator times only show that things run; they do not predict the phone.

| Step | Laptop | Emulator, first run | Emulator, second run, Python loaded |
|---|---|---|---|
| Start Python | not measured | 1.7 to 3.5 s | 0 |
| `import yt_dlp` | 0.7 to 1.0 s | 1.4 to 3.6 s | 0 |
| `curl_cffi`: one impersonated request, 47 targets | pass | pass | pass |
| YouTube metadata, first / second call | 5.9 to 9.2 s / 6.6 to 7.9 s, with Deno | **fail**: HTTP 429, 403 and "confirm you're not a bot" for the runner's address | **fail**, same |
| YouTube subtitle text | pass, 286 cues | not reached | not reached |
| yt-dlp, TikTok metadata | **unreliable**, see below | pass, 2 to 4 s | pass, about 1 s |
| Reader: details | 0.5 to 0.7 s | 0.6 to 0.8 s | 0.3 to 0.4 s |
| Reader: transcript, 51 segments | 0.4 to 0.6 s | 0.6 to 0.9 s | 0.7 to 0.8 s |
| Reader: first comment page (video counter: 529) | 0.8 to 1.0 s | 1.0 to 1.2 s | 0.3 s |
| Reader: replies of one comment | 0.3 s | 0.2 to 0.3 s | 0.2 to 0.3 s |
| 300 local `curl_cffi` requests | 0.7 s | 1.4 s | 1.3 s |

Emulator columns are the Python 3.14 variant, final CI run 51784338382 and the runs before it.

**Two process deaths on the emulator.** The 3.14 variant died in step 5 in two of its eight runs; the 3.13 variant did not die in nine. The first death left no log. The second is a SIGSEGV whose whole native stack is inside `libndk_translation.so`, the emulator's own arm64 translator, while it was optimising translated code. A phone has no such layer, so it should not happen there, but only the phone can confirm it. The CI script retries only for that exact crash. The final green run needed no retry.

What we learned:

- **YouTube without a JS runtime** (laptop, runtimes hidden): metadata, 30 manual and 162 automatic tracks and the same 27,333 characters of subtitles. Only formats were fewer (98 instead of 105), plus yt-dlp's deprecation warning. It was also faster, about 3 s against 6 to 9 s. The spike APK contains no JS runtime.
- **yt-dlp on TikTok is unreliable from the laptop.** TikTok first serves a challenge page. yt-dlp solves it, and then about half of the calls (6 of 12) still got HTTP 403. The app retries once and keeps both attempts in the report.
- **The TikTok reader worked in every run** that was not cut off by those two deaths, on the laptop and the emulator. It uses TikTok's signed web API, not the page with the challenge. The number of comments on the first page varies between runs (30 to 35).

## Unknown until the phone run

- Whether anything here works on the phone itself: the emulator translates arm64 code, which is not the same as running it. This includes the two crashes above.
- Real times: `Python.start`, `import yt_dlp`, first call against second call.
- YouTube metadata and subtitles on Android.
- TikTok from the phone's own connection.

Not covered by this spike: updating yt-dlp at run time, cancelling a running call, memory use, and live chat or long comment threads.

## What replacing youtubedl-android would involve

It fits the current split, because Dart already builds the arguments and parses the output. Sizes are estimates from reading the code, not measured.

| Where | Change | Size |
|---|---|---|
| `packages/gleaner_engine/android/.../GleanerEnginePlugin.kt` (111 lines) | Rewrite `init`, `run`, `kill` and `activate` on Chaquopy | Medium |
| New Python bridge module | `run(id, args, on_line)`: parse the same yt-dlp arguments, capture stdout and stderr per call, return an exit code | Medium |
| Cancel | **Main design problem.** Today a process is killed. In-process Python has none, and the contract asks for a stop within 2 seconds. Either stop cooperatively from yt-dlp's logger and network hooks, or run Python in a second Android process that can be killed, which loses the loaded interpreter after a cancel | Large |
| `lib/src/updater.dart`, `AndroidTarget` in `android.dart` | Unpack a downloaded yt-dlp into `versions/<tag>` and put it first on `sys.path`. A switch takes effect at the next process start. `curl_cffi` and `cffi` can only change with an app update | Medium |
| Android Gradle files, `ci.yml` | Add the Chaquopy plugin (one module only), Python 3.14 on the build machine, the cffi wheel job | Small |
| `lib/src/args.dart` | Drop the ffmpeg workaround; add `--no-check-formats` | Small |
| JS runtime | youtubedl-android ships QuickJS today. We would build and ship our own `libqjs.so` for the JS retry path (D-029, D-032) | Medium |
| TikTok reader | A second source beside yt-dlp, mapped to the core models for transcript, comments and replies. This changes the "only yt-dlp" rule, so it needs an owner decision | Medium |
| `licenses/`, engine tests | Chaquopy, CPython 3.14, curl_cffi, cffi, libffi and reader licences; tests for the bridge, cancel and update | Small to medium |

Suggested order: phone run, then a small test of cancel and run-time update, then decide.

## Run it

- Laptop: `python -m venv .venv`, install `yt-dlp yt-dlp-ejs curl_cffi requests`, then `python laptop_run.py [youtube_url] [tiktok_url]`.
- APK: push to `spike/chaquopy`. `.github/workflows/spike-chaquopy.yml` builds cffi, both APK variants, checks that every native library is arm64 (`ci/verify_apk.py`) and runs both on the emulator (`ci/emulator_test.sh`).
- Each CI build has a new debug key, so uninstall the old spike app before installing a new one.
