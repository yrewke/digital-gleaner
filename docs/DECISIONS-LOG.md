# Decisions log

Owner of this file: the manager. Every technical or design decision the team makes while Ahmed is away goes here, newest last. Ahmed reviews the whole log at the end.

Two areas stay with Ahmed and are never decided by the team: the licence, and anything that changes the product scope (text only, no video). Entries that touch them are marked **Needs Ahmed**.

Columns: date, decision, why, alternatives, who decided, Ahmed review (Needs Ahmed = must decide; Review = please look; FYI = no action).

## Entries

### D-001 · 2026-12-03 · Engine interface lives in `gleaner_core`
- **Decision:** `GleanerEngine` and `OptionEntry` are defined in pure-Dart `gleaner_core`; `gleaner_engine` holds only adapters, the registry entries and the updater.
- **Why:** the queue, UI and tests run against `FakeGleanerEngine` without Flutter or yt-dlp; Digital Shadow can depend on core alone.
- **Alternatives:** interface inside `gleaner_engine` (forces every consumer to pull the plugin).
- **Who:** manager. **Ahmed:** FYI.

### D-002 · 2026-12-03 · Advanced options: specs in core, flags in engine
- **Decision:** `OptionSpec` (no flags) in core; `OptionEntry(spec, toArgs)` list in the engine. UI renders from `engine.options`.
- **Why:** TEAM.md rules 2 and 3: a yt-dlp change touches only the engine; a new option is one entry.
- **Alternatives:** flags in the spec (leaks yt-dlp into UI types).
- **Who:** manager. **Ahmed:** FYI.

### D-003 · 2026-12-03 · One error type, one progress stream
- **Decision:** only `GleanerError(code, …)` leaves the engine; reap progress is `ReapProgress` events ending in `ReapDone`. `detail` holds raw yt-dlp text for diagnostics only.
- **Why:** UI maps a small enum to text; yt-dlp wording can change freely.
- **Alternatives:** exception hierarchy per case (more types, same information).
- **Who:** manager. **Ahmed:** FYI.

### D-004 · 2026-12-03 · Pack formats
- **Decision:** JSON with `_note_for_ai` first, keys never dropped, times in seconds; CSV per owner columns, UTF-8 BOM, every field quoted, CRLF; Markdown layout in CONTRACTS.md 5.3; file names `<title> [<id>].<ext>` or `gleaner-pack-<date>-<time>.<ext>`.
- **Why:** GLEANER.md rules plus predictable parsing by code and AI.
- **Alternatives:** times as `hh:mm:ss` strings in JSON/CSV (harder to compute with).
- **Who:** manager. **Ahmed:** Review.

### D-005 · 2026-12-03 · Queue and pacing live in core
- **Decision:** `ReapQueue` in core: one at a time, 5 to 10 s between videos, rate-limit backoff 1, 2, 4 … 60 min, 3 network retries, `engineBroken` pauses all, state persisted.
- **Why:** GLEANER.md rate-limit rules, testable with fake clock and engine.
- **Alternatives:** pacing inside the engine (harder to test, mixes concerns).
- **Who:** manager (spec), Codex (code). **Ahmed:** FYI.

### D-006 · 2026-12-04 · CSV extra types and transcript languages
- **Decision:** CSV `chapter` and `live_chat` rows when those options are on; transcripts default to original + English, switch "Original language only".
- **Who:** Ahmed (decided). **Ahmed:** done.

### D-007 · 2026-12-04 · One Dart updater for both platforms
- **Decision:** not the youtubedl-android updater. Download, `SHA2-256SUMS` check, install into `versions/<tag>`, smoke test, keep previous, roll back on failure.
- **Why:** the library updater has no hash check, deletes the old version first, and has no smoke test or rollback (TEAM.md rule 2 requires rollback).
- **Alternatives:** library updater on Android plus our own on Windows.
- **Who:** engine engineer, approved by manager. **Ahmed:** FYI.

### D-008 · 2026-12-04 · Windows uses the onedir `yt-dlp_win.zip` build
- **Why:** starts in 4 to 7 s versus 9 s for the onefile exe on the dev laptop.
- **Alternatives:** onefile `yt-dlp.exe` (simpler file, slower start).
- **Who:** engine engineer, approved by manager. **Ahmed:** FYI.

### D-009 · 2026-12-04 · QuickJS as YouTube JS runtime on Windows
- **Decision:** ship pinned QuickJS-ng `qjs.exe` (MIT) beside yt-dlp; pass `--js-runtimes quickjs:<path>`.
- **Who:** Ahmed (approved). **Ahmed:** done.

### D-010 · 2026-12-04 · No network at app start
- **Decision:** a missing or changed `qjs.exe` makes the engine run degraded and report `jsRuntimeOk = false`; it is fetched only inside `update()`, which the user starts.
- **Why:** GLEANER.md privacy: nothing leaves without a user action; network only to the source platform.
- **Alternatives:** silent fetch at start (faster recovery, breaks the privacy rule).
- **Who:** manager. **Ahmed:** FYI.

### D-011 · 2026-12-04 · Exact transcript tracks only
- **Decision:** never `--sub-langs` wildcards; `orig` = original track, `en` = manual English or the single auto-translation; English original fetched once; missing English = warning, not failure.
- **Why:** `en.*` pulled every translated track and caused HTTP 429 in the spike.
- **Who:** engine engineer, approved by manager. **Ahmed:** FYI.

### D-012 · 2026-12-04 · Reap stage order is free between `info` and `done`
- **Why:** yt-dlp fetches comments during extraction, before transcripts. UI marks a stage done when a later one starts.
- **Who:** engine engineer, approved by manager. **Ahmed:** FYI.

### D-013 · 2026-12-04 · `quickSummary(url)` added to the engine
- **Decision:** offline id + thumbnail URL from the link, shown while the 14 to 31 s probe runs.
- **Why:** a single-video probe cannot be made faster with `--flat-playlist`.
- **Who:** manager, built by engine engineer. **Ahmed:** FYI.

### D-014 · 2026-12-04 · Platform comment total
- **Decision:** `VideoSummary.commentCount` holds the platform total, read from yt-dlp comment page lines because `--write-comments` overwrites `comment_count` with the fetched count. Markdown shows "reaped of total".
- **Who:** manager and engine engineer. **Ahmed:** FYI.

### D-015 · 2026-12-04 · Android build settings
- **Decision:** `app/android` minSdk 24 and `jniLibs.useLegacyPackaging = true`.
- **Why:** youtubedl-android runs Python and QuickJS as extracted native files.
- **Who:** manager. **Ahmed:** FYI.

### D-016 · 2026-12-04 · youtubedl-android is GPL-3.0 · **Closed: Ahmed chose GPL-3.0**
- **Fact:** the Android engine depends on youtubedl-android 0.18.1, licensed GPL-3.0. Linked into the APK, it very likely makes the Android app GPL-3.0. yt-dlp binaries also bundle GPL-2.0+, LGPL and MPL-2.0 parts (texts shipped in `packages/gleaner_engine/licenses/`).
- **Conflict to know:** a non-commercial licence adds a restriction that GPL-3.0 does not allow. So a non-commercial licence for the Android app is very likely incompatible with youtubedl-android. Options: (A) GPL-3.0 for the Android build, (B) replace youtubedl-android with our own Python + yt-dlp bundle (large job, and yt-dlp's bundled GPL parts still need care), (C) legal advice.
- **Team action meanwhile:** code stays licence-neutral (no licence file added); no new GPL dependency without a log entry here.
- **Who:** engine engineer found it; Ahmed decided.
- **Resolution (Ahmed, 2026-12-04):** Digital Gleaner is licensed GPL-3.0-or-later. Gleaner stays a separate app from Digital Shadow and talks to it only through the local protocol, so Digital Shadow's licence remains a free choice. Copyleft dependencies are allowed for Gleaner; each one is still logged here. Done: `LICENSE` (canonical GPL-3.0 text) and `NOTICE` at the repo root; README licence section; About screen shows the licence (task 009). No per-file headers: the root `LICENSE` and `NOTICE` cover the repository, and they keep files short (standard practice for GPL projects that use a notice file).

### D-017 · 2026-12-04 · Team autonomy while Ahmed is away
- **Decision:** manager and engine engineer decide technical and design questions within TEAM.md and GLEANER.md; each decision is logged here. Licence and scope stay with Ahmed.
- **Who:** Ahmed (instruction via the main session). **Ahmed:** done.

### D-018 · 2026-12-04 · Error mapping rules (engine)
- **Decision:** (a) "Private video" maps to `unavailable`, even with yt-dlp's `--cookies` hint. (b) The geo rule matches "available in your country" (YouTube: "has not made this video available in your country"). (c) YouTube "try again later", the session limit and captcha map to `rateLimited` with `retryAfter` 1 h. (d) Strong sign-in phrases (age gate, members-only, TikTok "Log in for access") are checked before `unavailable`; weak ones (`--cookies`, "sign in") after it.
- **Why:** the app never signs in by default, so private is simply unavailable; YouTube's real geo text was missed; yt-dlp says the session is rate-limited "for up to an hour", so a later retry works; members-only can arrive as "Video unavailable. … members …".
- **Alternatives:** private as `needsSignIn` (rejected: misleading without sign-in); session limit as `unavailable` (rejected: retry works); one sign-in rule (rejected: misreads private videos).
- **Evidence:** 14 stderr samples in `packages/gleaner_engine/test/fixtures/stderr_samples.json`. Only the subtitle-429 case is captured from live output; 13 are built from yt-dlp 2026.11.23 source and get checked on the phone run.
- **Who:** engine engineer, approved by manager. **Ahmed:** FYI.

### D-019 · 2026-12-04 · App engine wiring and fallback
- **Decision:** `createAppEngine()` in `app/lib/engine_setup.dart`: Android `createEngine()`; Windows `createEngine(dataDir: <app support>, bundledYtDlp: <exe dir>/engine/yt-dlp.exe)` with `qjs.exe` beside it. If start fails, `UnavailableEngine` (in `gleaner_engine`): `status().ready = false`, calls fail with `engineBroken`, `update()` reports the reason, so the UI still opens and Settings can repair. A missing bundled yt-dlp on Windows is not a start failure: the real engine starts not ready and `update()` installs yt-dlp. The fake engine is reachable only in debug with `--dart-define=GLEANER_FAKE_ENGINE=true`.
- **Why:** the app must open and self-repair even when yt-dlp is missing or broken; never ship the fake.
- **Alternatives:** crash or a blocking error screen (rejected); an app-local fallback class (rejected: not testable or reusable by Digital Shadow).
- **Who:** engine engineer, approved by manager. **Ahmed:** FYI.

### D-020 · 2026-12-04 · Long reaps on the phone: hold in background, keep screen awake in front
- **Decision:** while the app is in front and the queue has work, keep the screen awake (`wakelock_plus`, no permission). When the user leaves the app, the queue is held: the current reap may finish, no new item starts; it continues on return. The hold is not persisted (`ReapQueue.setHeld`), so a restart never leaves the queue stuck. If HiOS kills the app mid-reap, the engine's `recover()` cleans temp folders and the restored queue redoes the item (no data loss; the archive line is written only on success). A notice on the queue screen and video page says this. The collection page always sends a `limit`.
- **Why:** GLEANER.md: V1 is a foreground queue, background reaping is a later version, and there are no upfront permission prompts. HiOS kills background apps aggressively (TEAM.md).
- **Alternatives:** foreground service with a notification (rejected: V1 rule "no foreground service or notification", and later-version scope); HiOS battery-exemption prompt (rejected: upfront permission prompt); cancel the active reap on leave (rejected: wastes work already done).
- **Who:** manager (engine risk found by the engine engineer). **Ahmed:** Review.
- **Built in:** `ReapQueue.setHeld` (manager, core) and Codex task 011 (app).

### D-021 · 2026-12-04 · Licence notices without per-file headers
- **Decision:** repository licence is stated by root `LICENSE` + `NOTICE` and the README; source files carry no headers. "GPL-3.0-or-later" wording, as the GPL's own "How to apply" text suggests.
- **Why:** headers in hundreds of generated and hand-written files add noise; the notice file plus LICENSE is a common and sufficient practice.
- **Alternatives:** SPDX header (`// SPDX-License-Identifier: GPL-3.0-or-later`) in every Dart file (easy to add later with one script if Ahmed prefers); "GPL-3.0-only" (rejected: "or later" keeps compatibility with future GPL versions; Ahmed may change it).
- **Who:** manager. **Ahmed:** Review ("or later" vs "only").

### D-022 · 2026-12-04 · New dependencies from tasks 005 and 011
- **Decision:** accepted `receive_sharing_intent` 1.9.0 (Apache-2.0), `shared_preferences`, `path_provider` (BSD-3-Clause, Flutter team), `flutter_svg` 2.5.1 (MIT), `wakelock_plus` 1.8.2 (BSD-3-Clause). No copyleft added.
- **Why:** share intake, settings storage, export folder, pixelarticons SVGs, keep-awake while reaping (D-020).
- **Who:** manager. **Ahmed:** FYI.

### D-023 · 2026-12-04 · CI analyze: infos do not fail the build
- **Decision:** CI runs `flutter analyze --no-pub --no-fatal-infos`. Errors and warnings still fail CI.
- **Why:** the first CI run failed only on info lints. Most infos come from Flutter 3.47 deprecating the `material.dart` import in favour of `material_ui`, which touches every screen. A migration task can follow later.
- **Alternatives:** fix every info now (a big change during testing); silence the lints in `analysis_options.yaml` (that hides them locally too).
- **Who:** manager. **Ahmed:** no review needed.

### D-024 · 2026-12-04 · Testing-mode fixes changed tests, not product code
- **Decision:** the 6 ui and 3 app test failures were caused by test timing or the test setup. Fixed in the tests: ab83ac2 and 992fbb6. Kept as designed: `QueueLifecycle` treats an unknown start state as held until the platform reports `resumed`.
- **Why:** the screens behave correctly with real frames. The fake-async tests needed a real-loop turn or an extra pump.
- **Risk:** if a platform never reports `resumed`, the queue never starts. The Windows smoke run and the phone run check this.
- **Who:** manager. **Ahmed:** no review needed.

### D-025 · 2026-12-04 · Android compileSdk 37
- **Decision:** `compileSdk = maxOf(37, flutter.compileSdkVersion)`. `targetSdk` and `minSdk` stay the same.
- **Why:** the CI APK build failed in `checkDebugAarMetadata`, because `receive_sharing_intent` needs compileSdk 37 and Flutter's default is 36. compileSdk only changes which APIs the build can see; app behaviour stays the same.
- **Who:** manager. **Ahmed:** no review needed.

### D-026 · 2026-12-04 · Queue hold: no lifecycle state means in front; desktops never hold
- **Decision:** `QueueLifecycle` treats a null `lifecycleState` as `resumed`. Holding the queue in the background (D-020) now applies to Android and iOS only. A desktop keeps reaping while hidden or minimised. Test hook: `holdInBackground`.
- **Why:** the first real reap on Windows stayed `waiting` forever. `WidgetsBinding.lifecycleState` stayed null, so the queue was never released (the risk named in D-024). A desktop OS does not kill a background app, so holding there only stops work.
- **Alternatives:** wait for a platform `resumed` (it never arrived on Windows); hold on every platform (stops reaping when the window is minimised).
- **Who:** manager. **Ahmed:** FYI (narrows D-020 to phones).

### D-027 · 2026-12-04 · Windows JS runtime: deno first when installed, shipped QuickJS as fallback
- **Decision:** keep yt-dlp's default JS runtimes and add the bundled QuickJS (`--js-runtimes quickjs:<engine>/qjs.exe`). yt-dlp picks deno from PATH when it exists. No `--no-js-runtimes`.
- **Why:** measured by the engine engineer on 2026-12-04. One YouTube `-J` call takes about 17 s with deno, and 43 s (warm cache) to 57 s (cold) with QuickJS. QuickJS solves the challenge again on every call. With the fallback, the app works on every machine either way.
- **Alternatives:** force QuickJS (same behaviour on every machine, but 30 to 40 s slower per call wherever deno exists).
- **Note:** Android has QuickJS only, so expect 40 s or more per YouTube call on the phone. TEST-PLAN A2 records it.
- **Who:** engine engineer, accepted by manager. **Ahmed:** FYI.

### D-028 · 2026-12-04 · Reap speed matters more than app size
- **Decision (Ahmed):** speed comes before download size. The engine engineer has a speed task: (1) a no-JS path first (`--extractor-args youtube:player_skip=js`; captions stayed in the main session's test), (2) a bundled fast JS runtime on Windows (Deno, Bun or Node, chosen by measurement), (3) one yt-dlp process for several URLs in collections and the queue, (4) a no-JS measurement on the phone.
- **Why:** one YouTube call takes 43-57 s with QuickJS (D-027), and Android has QuickJS only.
- **Follow-up:** the engine engineer reports each choice; the manager logs it here. The phone run measures the no-JS path (TEST-PLAN A10).
- **Who:** Ahmed, through the main session. **Ahmed:** decided.

### D-029 · 2026-12-04 · YouTube text: no-JS first, one JS retry
- **Decision:** YouTube probes and reaps first run with `--extractor-args youtube:player_skip=js` and `--no-js-runtimes`. One retry with the JS path follows when the no-JS run fails, or when requested captions or comments are missing or empty. No retry after rate limit, cancel, network error or unsupported link (a JS run cannot fix them). All YouTube extractor args go in one `--extractor-args` value, because a second `youtube:` value replaces the first.
- **Why:** measured 2026-12-04, Light reap, 3 videos x 2 runs, median: no JS 21 s, Deno 30 s, Node 33 s, QuickJS 64 s. Gleaner never downloads media, and only media formats need the JS player.
- **Cost:** a video with no captions in the requested language, or with comments off, pays the no-JS run plus the JS run. Private and removed videos also retry once, in case the no-JS error is wrong.
- **Check:** phone run A10 (QuickJS is Android's only runtime, so the no-JS gain is largest there).
- **Who:** engine engineer (design and measurements), Codex task 013 (607db9a), manager review (retry list narrowed). **Ahmed:** decided speed first (D-028).

### D-030 · 2026-12-04 · Windows bundles Deno v2.9.8 as the JS runtime
- **Decision:** CI fetches the pinned Deno v2.9.8 x64 zip (SHA-256 in `pins.dart`) and ships `engine/deno.exe` with its MIT licence. Runtime order: bundled Deno, then Deno 2.3+ on PATH, then the bundled QuickJS. Replaces D-027 (deno only when the user has it).
- **Why:** chosen by measurement: Deno 30 s against Node 33 s and QuickJS 64 s per Light reap. Bun was not measured (not installed). Deno also wins as yt-dlp's default and most tested runtime; deno.exe is 98 MB against Node's 87 MB. The engine engineer confirmed the zip SHA against the publisher's .sha256sum. The Windows download grows by the Deno binary; Ahmed put speed before size (D-028).
- **Who:** engine engineer (measurements), Codex task 013 (4b962d8), manager review. **Ahmed:** FYI.

### D-031 · 2026-12-04 · No batching of several URLs into one yt-dlp process in V1
- **Decision:** each video keeps its own yt-dlp runs. Item 3 of the D-028 speed task is skipped for V1.
- **Why:** yt-dlp startup is about 4 s x 2 runs per reap, small next to the queue pause of 5-10 s per platform. One process for several URLs loses per-video progress, cancel, error mapping and pacing.
- **Alternatives:** batch with `--sleep-interval`.
- **Later:** fold the subtitle run into run 1 when the probe already knows the track keys (about 5-8 s saved per single reap). Skip the JS retry when progress lines show about 0 comments (D-029 cost).
- **Who:** engine engineer, accepted by manager. **Ahmed:** FYI (narrows D-028).

### D-032 · 2026-12-04 · JS retry only when no-JS info says text exists but is missing
- **Decision:** narrows D-029. A reap retries with JS only when (a) a requested track is listed in `subtitles` or `automatic_captions` but no cues arrived, or (b) `comment_count` is above 0 but no comments arrived. An unlisted track, comments off, or zero comments finish on the no-JS run.
- **Why:** removes the D-029 double run for videos without captions or with comments off. Checked 2026-12-04 on aircAruvnKk and kJQP7kiw5Fk: `subtitles`, `automatic_captions` and `comment_count` are the same with and without `player_skip=js`, so the no-JS listing can be trusted.
- **Risk:** if YouTube ever hides a track from the no-JS listing only, that track is reported as missing (`noTranscript` warning) instead of retried. Phone A10 compares captions.
- **Who:** proposed by the main session, checked and done by manager. **Ahmed:** no review needed.

### D-033 · 2026-12-04 · Keep two yt-dlp runs per reap; D-032 comment check fixed
- **Decision:** the reap keeps run 1 (extraction) and run 2 (subtitles). The subtitle run is not folded into run 1.
- **Why:** built and measured by the engine engineer on aircAruvnKk. One run with subtitles took 24.6-25.5 s, two runs took 15-27 s. In the app-path test the fold was slower in all 3 rounds (27-29 s against 15-22 s). Nothing was committed.
- **Alternatives:** fold when the probe already knows the track keys (dropped: no measured gain).
- **D-032 fix (c0a1729):** yt-dlp overwrites `comment_count` with the fetched count, so the comment retry could never fire. The platform total from the progress line `(x/~N)` now decides; `comment_count` is the fallback.
- **Also done (engine backlog):** bundled `deno.exe` hash-checked at start against `denoExeSha256`, stamped by size and mtime so the 98 MB hash runs only when the file changes (f83b745); fetch tool finds `deno.txt` from the package folder and checks the unzipped `deno.exe` (4320a8b).
- **Who:** engine engineer, reviewed by manager. **Ahmed:** no review needed.

### D-034 · 2026-12-05 · Desktop shortcut hints use ink step a1
- **Decision:** the keyboard hints after button labels (`⏎`, `ESC`) use `a1` (64%), not `a2` as task 014 asked.
- **Why:** task 016 found that `a2` fails the text contrast check. `a1` still reads as faint next to full-ink labels.
- **Who:** Codex (016), accepted by manager. **Ahmed:** FYI (brand "faint keyboard shortcut").

### D-035 · 2026-12-05 · CI: one test job on Linux, builds depend on it
- **Decision:** analyze and tests run once, in a `test` job on `ubuntu-latest`. The `android` and `windows` jobs build only after it passes. Pub, Gradle and Flutter SDK caches are on. `concurrency` cancels an older run on the same ref, PR branches included.
- **Why:** both jobs ran the full test suite before; CI time roughly halves.
- **Risk:** tests no longer run on Windows. Engine path handling is only checked by the local Windows runs and the Windows build. Pub cache keys include `pubspec.yaml`, because only `app/pubspec.lock` is committed.
- **Who:** Codex task 024 (44af14a), accepted by manager. **Ahmed:** no review needed.

### D-036 · 2026-12-05 · First phone install: next batch
- **Found (Ahmed, sideloaded CI APK from run 47527479072):** the engine stays at the bundled yt-dlp 2025.11.12 and the engine test shows unavailable. TikTok fails ("Unable to extract webpage video data", with an impersonation warning). A missing ffmpeg-location warning appears. The launcher shows the default Flutter icon, there is no splash, and Play Protect warns.
- **Decision:** the engine engineer takes the engine items: why no update, automatic update on first start and when old, removing `--ffmpeg-location`, and TikTok without impersonation. Task 026 (worker) does the launcher icons, the notification icon and the native splash from the brand files in `mark/gleaner/`, which are the source of truth for the mark.
- **Pending Ahmed:** release signing key and application id (`com.irewak.digital_gleaner` today). The Play Protect warning is expected for a debug-signed sideload.
- **Who:** manager. **Ahmed:** FYI; the signing decision is his.

### D-037 · 2026-12-05 · Codex runs through Codeg only; old runner retired
- **Decision:** `team/codex-queue.sh` (`codex exec` loop) is deleted. Codex tasks go through Digital Space Codeg with a Gleaner-only team config, its own port and its own Codex thread, kept outside this public repo (it holds local paths and a token). Codex stops at 95% of its 5-hour window and writes `team/reports/codex-handover.md`.
- **Why:** Ahmed's global rule of 2026-12-05: Codex and OpenCode workers only through Codeg `team.mjs`, one config per project, never another project's thread.
- **Who:** Ahmed (rule), manager (setup). **Ahmed:** FYI.

### D-038 · 2026-12-25 · Android: Chaquopy in a killable process replaces youtubedl-android
- **Decision:** Android runs Python through Chaquopy 17.2.0 (MIT), with yt-dlp, curl_cffi and the TikTok reader in the same Python. Python lives in two service processes, `:engine1` and `:engine2`, one run each at a time. Cancel kills the process. QuickJS-ng is built from source and passed to yt-dlp as before, so the JS retry of D-029 stays.
- **Why:** curl_cffi, which both readers need for TikTok, has Android wheels that work here and not in youtubedl-android. Cancel evidence, CI emulator runs 51800423975, 51802074413 and 51804647841: asking a blocked call to stop with an exception ended a Python loop at once, but a plain socket read was still blocked after 8 seconds, and a curl read in one of two logged runs. Killing the process passed 12 of 12 in each run (Python loop, socket read, curl read, QuickJS), with no files coming back and no QuickJS left over. It took 1.0 to 1.2 seconds, of which one second was our own wait; without that wait, 19 to 74 ms. A cancelled reap through the engine removed its folder, and a link check in the other process survived.
- **Update evidence, same runs:** a damaged download was refused by its SHA-256, a failing smoke test went back to the bundled version, the real yt-dlp 2026.12.12 replaced the bundled 2026.11.23 without an app update, and a manual rollback worked.
- **Python 3.13, not 3.14:** curl_cffi asks for cffi 2.1.1, which has no Android wheel. Chaquopy's cffi 1.17.1 for Python 3.13 works with it, needs no build of our own, and had 0 emulator deaths in 9 runs. Python 3.14 with a self-built cffi died in 2 of 8, inside the emulator's ARM translator.
- **Limits:** arm64 only, because curl_cffi publishes no other Android wheels. Not yet run on a phone: youtubedl-android stays on `main` until Ahmed has tested the branch build.
- **Alternatives:** cooperative stop in one process (fails the 2-second rule), keeping youtubedl-android (no TikTok comments).
- **Who:** engine worker. **Ahmed:** approved the plan; phone test pending.

### D-039 · 2026-12-25 · One engine, several readers inside it
- **Decision:** replaces "only yt-dlp talks to platforms". Single TikTok videos use a second reader (an unchanged part of omkarcloud/tiktok-scraper plus our own wrapper) for details, transcript, comments and replies. Everything else, TikTok profiles included, stays on yt-dlp. The reader writes yt-dlp's field names, so the same parser reads both. If it fails, yt-dlp does the reap; if comments or transcript are then missing, the reap succeeds with the existing `partialComments` or `noTranscript` warning, and the real reason goes to diagnostics.
- **Comment refill:** TikTok says "no more pages" too early and gives no error. While the held count is below the platform counter and the preset asks for more, the reader walks again, at most 3 more passes within 90 seconds, and merges by comment id. It stops when a pass adds nothing. Nothing that is held is dropped. A remaining gap shows as "X of Y" with `partialComments`. Measured on 2026-12-25 with the full preset: 313 of 529, 295 then 296 of 311, and 245 of 380. The refill added 0, 1 and 0 comments, so most of the gap is not served to signed-out visitors, or not at that time.
- **UI:** the user sees one tool. "yt-dlp" is gone from settings, hints and errors, which now say "أداة الحصاد" and "reaping engine" (the names `strings.dart` already used). Real names stay in diagnostics, licences and packs. The Comments tab now shows the `partialComments` text, because an empty list without it looked like "no comments". The raw reason of a failed update moved from Settings to diagnostics, since it names the tools.
- **Golden images updated:** About (the label) and the export sheet (the JSON byte count grew by the new `produced_by` line).
- **Who:** Ahmed (the rule and the second source), engine worker (the rest). **Ahmed:** decided.

### D-040 · 2026-12-25 · Windows: the reader ships with python.org's embeddable Python
- **Decision:** `engine/reader/` holds Python 3.14.11 (embeddable), curl_cffi, cffi, certifi and the reader, all pinned by SHA-256 and assembled by `tool/fetch_windows_bins.dart`. The user needs no Python; the folder ignores an installed one.
- **Measured** on the development laptop, medians of 15 alternating starts: bare start 0.12 to 0.14 s against 0.25 s for a PyInstaller folder; start with all imports and one signed request 0.60 s against 0.58 to 0.59 s after storing the standard library uncompressed and precompiling (0.65 to 0.79 s before). Size 36 MB on disk against 30 MB.
- **Why:** the speeds are equal for real work and better for a bare start, and the reader's own code stays plain files, so an update replaces a small zip instead of a whole frozen build.
- **Alternatives:** PyInstaller folder; adding the reader to the yt-dlp build (not possible without building yt-dlp ourselves).
- **Who:** engine worker. **Ahmed:** no review needed.

### D-041 · 2026-12-25 · Pack version 1 gains `produced_by`
- **Decision:** each video has `produced_by` (tool and version) right after `yt_dlp`. `yt_dlp` is null when yt-dlp did not read the video. The Markdown "Reaped" line uses the same name. The version stays 1.
- **Why:** `yt_dlp` must not claim data that another reader produced. An added key is the smallest change, and `null` already means "absent" in this format.
- **Risk:** a consumer that requires `yt_dlp` to be a string fails on TikTok videos. None is known.
- **Who:** engine worker. **Ahmed:** FYI.

### D-042 · 2026-12-25 · Reader updates: mechanism ready, no source yet
- **Decision:** the update button can update the reader like yt-dlp: `gleaner-reader.zip` and `SHA2-256SUMS` from a release, checksum, offline smoke test, rollback. `tool/pack_reader.py release` builds both files. `readerReleaseApi` in `create_desktop.dart` is null, so nothing is contacted and nothing is published.
- **To turn it on:** a public address that answers like GitHub's "latest release". This repo's own "latest" is the app release, so it needs a separate small repo. The app must not accept a reader that needs newer Python packages than the bundled ones; the smoke test catches that.
- **Also fixed:** on Windows the smoke test of a new yt-dlp started the old binary, because the new version was not recorded yet, so every real update would have rolled back. Main still has this fault.
- **Who:** engine worker. **Ahmed:** decide whether and where to host it.

### D-043 · 2026-12-25 · Command line program and MCP server in one `gleaner.exe`
- **Decision:** new pure Dart package `packages/gleaner_cli`, compiled with `dart compile exe`, shipped with the same `engine/` folder as the Windows app. `gleaner mcp` is the server. It succeeds the Python server and keeps its six tool names; `save_pack` is new (a full pack into a file). Manual: `docs/CLI-MCP.md`.
- **Why a compiled Dart program:** it can call the engine itself, so there is no second copy of any logic. Start to `tools/list` measured on the development laptop: about 0.1 s warm. The engine starts with the first tool call.
- **MCP by hand, no package:** the needed part is small, and it has to speak both the handshake versions up to 2025-11-25 and 2026-07-28, which has none.
- **Time limits:** an MCP call has 150 s. The engine gives comments only at the end of a run, so a run that is stopped has nothing to hand over. The last part of the limit (30%, at least 25 s) is kept for a smaller second read: 20 comments without replies, or 10 list entries, marked `partial`.
- **Two calls at a time** in one server. More would start many programs on a small computer and get the connection limited.
- **Other choices, easy to change:** own data folder, not the app's, because the app does not take the update lock; no automatic update, only `gleaner update`; reaps are not recorded; `transcript` gives the original language only, where the app also gives English, because a second language doubles the text a model reads.
- **Who:** CLI worker. **Ahmed:** decide when to switch Claude to it, and whether it joins the releases.

### D-044 · 2026-12-25 · Engine: ready for more than one program
- **Split:** `create_desktop.dart` holds the desktop wiring, `lib/desktop.dart` exports it without Flutter. `createEngine` calls it; the app gets the same engine as before.
- **Cancel ends the whole tree:** `DesktopRunner` takes a `ProcessGuard`. The command line program puts every run into a Windows job object, so a JS runtime started by yt-dlp ends too, also when `gleaner.exe` itself is killed. The app passes no guard and works as before: there, a cancelled reap can leave a JS runtime running until it finishes by itself.
- **Versions in use are never deleted:** `deleteIfUnused` checks first. Found while testing: Windows lets a folder be renamed and half deleted while a program runs from it, so the check opens the `.exe` for writing, which Windows refuses while it runs. Applies to the app as well. It does not cover a downloaded reader version, which has no `.exe`; there is no source for those yet (D-042).
- **Placeholder titles:** for a missing or private YouTube video the JS-free call succeeds with the title "youtube video #<id>" and nothing else, and the app reports a good reap. The engine now refuses that title, asks again with JS and gets the real reason. App and command line both do this (2026-12-26; first it was a switch only the command line set). "This video is unavailable" now counts as `unavailable` everywhere.
- **New optional data:** `Reap.extras` and `CollectionPage.followerCount`, for `info`. The TikTok reader passes on reposts, saves, followers and sound that it already had (reader version 2026.12.25.1). Packs are unchanged.
- **Who:** CLI worker. **Ahmed:** no review needed.

### D-045 · 2026-12-26 · Merge to main before the phone test
- **Decision:** `feature/one-engine` and `feature/cli-mcp` go into `main` now. Phone findings follow as fixes.
- **Known gap:** the Android build is proven on the CI emulator only, and no full YouTube reap ran there. No release until the phone run passes.
- **Who:** **Ahmed:** decided.
