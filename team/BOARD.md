# Task board

Owner of this file: the manager. Status values: `planned`, `ready`, `running`, `review`, `done`, `failed`, `blocked`.

| ID | Task | Owner | Depends on | Status |
|---|---|---|---|---|
| P0-A | Contracts: `docs/CONTRACTS.md`, Dart interfaces for core and engine, data model, option registry shape | Manager | none | done (in `packages/gleaner_core`) |
| P0-B | Engine spike: yt-dlp from Flutter on the Android phone and on Windows (YouTube info, transcript, comments) | Engine engineer | none | review (Windows passed; Android written, runs on the phone with Ahmed) |
| 001 | Repo skeleton: three packages and the app shell, analysis options, CI for Android and Windows | Codex | none | done (reviewed; landed inside f17dfdc) |
| 002 | Brand kit in `gleaner_ui`: tokens, fonts, pixel basket and progress animation, base components | Codex | 001 | done (reviewed; 48840b3, 912bf6d) |
| 003 | Core: contracts into package, VTT parser, comment tree, exporters, fake engine | Codex | 001, P0-A | done (reviewed; 617dc35) |
| 004 | Core: foreground queue, settings, history | Codex | 003 | done (reviewed; 5b1f2b6) |
| 005 | UI strings, service scope, app shell, share intent | Codex | 002, 004 | done (reviewed; 7dd9415) |
| 006 | Screens: home, share sheet, video page, preset sheet | Codex | 005 | done (reviewed; 0e448ac) |
| 007 | Screens: collection page, queue | Codex | 006 | done (reviewed; 70771cb) |
| 008 | Screens: result, export sheet | Codex | 006 | done (reviewed; 036a95d) |
| 009 | Screens: settings, about and diagnostics, advanced options | Codex | 006 | done (reviewed; f50248f) |
| E-1 | `gleaner_engine`: Dart arg builder, parsers, error map, desktop runner, Android bridge, updater | Engine engineer | P0-B, 003 | review (9a5b115; compiles after 003) |
| 010 | CI: bundle yt-dlp onedir and QuickJS into the Windows build | Codex | E-1 fetch script | done (reviewed; 35921c1) |
| 011 | App: hold queue in background, keep screen awake while reaping, queue notice | Codex | 007, 009 | done (reviewed; a0af9dc) |
| 012 | Export sheet builds bytes in a background isolate | Codex | 008 | done (reviewed; 5c0fd71) |
| T-1 | Contract tests for core models and pack format | Manager | 003 | done (passes, 48/48 core) |
| T-2 | App flow integration test: paste, reap, result, export, lifecycle hold | Manager | 011 | done (passes; 992fbb6) |

## Log

- 2026-12-03: Board created. Team charter in `TEAM.md`. Codex task 001 written as ready.
- 2026-12-03: Codex started task 001.
- 2026-12-03: Manager drafted `docs/CONTRACTS.md` and Dart interface drafts in `docs/contracts/` (P0-A, draft v1).
- 2026-12-03: Task 002 (brand kit) written as ready; runner takes it after 001. Tonight's mode: write code, no test or build runs.
- 2026-12-03: Engine interface moved into `gleaner_core` (pure Dart) so queue, UI and tests use `FakeGleanerEngine`; adapters stay in `gleaner_engine`. Contract sent to the engine engineer.
- 2026-12-03: Tasks 003 to 009 queued back to back (owner order: keep the runner busy tonight). Manager reviews each report as it lands and patches later tasks if needed.
- 2026-12-03: Codex finished task 001: failed. Report: team/reports/001.md
- 2026-12-03: Laptop shut down for the night. Runner stopped; task 001 reset to ready (partial files may exist; Codex should check and continue). Resume: bash team/codex-queue.sh from the repo root with Flutter on PATH.
- 2026-12-03: Codex started task 001.
- 2026-12-04: Resumed after restart. Task 001 reset to ready with a note about partial work. Runner restarted with stdin closed.
- 2026-12-04: Codex started task 001.
- 2026-12-04: Codex finished task 001: done. Report: team/reports/001.md
- 2026-12-04: Codex started task 002.
- 2026-12-04: Laptop restart. Runner fixed by the main session (stdin from /dev/null); 001 rerun and done. Manager reviewed 001: skeleton, CI and README fine; files landed inside the engine spike commit f17dfdc; report was in Arabic (later tasks now require English).
- 2026-12-04: P0-B: Windows passed (yt-dlp 2026.11.23, SHA checked, YouTube info, VTT, 100 comments, TikTok). Android spike app written, not yet run (tonight's mode). Engine engineer agreed the interface and starts `packages/gleaner_engine`.
- 2026-12-04: Manager contract tests written (`docs/contracts/gleaner_core/test/contract_test.dart`, task 003 copies them).
- 2026-12-04: Owner decisions on CONTRACTS.md section 9: CSV types `chapter` and `live_chat` approved (only when those options are on); transcript languages default to original plus English, with one settings switch "Original language only"; an English original is fetched once. Contract, contract test and tasks 003, 004, 009 updated.
- 2026-12-04: Owner approved QuickJS (`qjs.exe`, MIT) next to yt-dlp on Windows as the YouTube JS runtime. Recorded in CONTRACTS.md; About screen licence list (task 009) includes it.
- 2026-12-04: Codex 002 brand kit committed (48840b3); review pending report.
- 2026-12-04: Engine engineer committed `gleaner_engine` (9a5b115): YtDlpEngine, exact-track planner, parsers, error map, registry, archive, one updater, Kotlin runner, fixtures and tests. Contract section 6 relaxed: `info` first, `done` last, order between free. Manager set `app/android` minSdk 24 and legacy jniLibs packaging for youtubedl-android.
- 2026-12-04: Task 010 (Windows engine bundle in CI) queued. Engine engineer owns `tool/fetch_windows_bins.dart` and the app engine wiring after 005.
- 2026-12-04: Codex finished task 002: done. Report: team/reports/002.md
- 2026-12-04: Codex started task 003.
- 2026-12-04: Manager reviewed 002: tokens, fonts and licences, 33 icons, basket, 14 components, gallery, tests. Accepted. Known gap: `app/lib/main.dart` still uses the removed placeholder; task 005 rewrites it.
- 2026-12-04: Licence finding (engine engineer, 57861ce): youtubedl-android is GPL-3.0, so the Android APK very likely must ship under GPL-3.0; yt-dlp binaries bundle GPL/LGPL/MPL parts. Raised to Ahmed. Licence texts in `packages/gleaner_engine/licenses/`; task 009 reads them.
- 2026-12-04: Engine fetch tool committed (2f6d956), pins in `lib/src/pins.dart`. Contract addition: `GleanerEngine.quickSummary(url)` (offline id + thumbnail while the slow probe runs). Task 006 and 010 updated. Manager patches `packages/gleaner_core` after 003 lands.
- 2026-12-04: Engine: QuickJS privacy fix (1871331, no fetch at start, only in update()) and quickSummary (28420c9, YouTube and TikTok URL shapes, tests). Contract: EngineStatus.jsRuntimeOk / jsRuntimeProblem added (f491e36).
- 2026-12-04: Codex finished task 003: done. Report: team/reports/003.md
- 2026-12-04: Codex started task 004.
- 2026-12-04: Manager reviewed 003 (617dc35): contract copied unchanged, VTT rolling-duplicate logic, comment tree, exporters, fake engine with quickSummary. Accepted. Contract question answered with `VideoSummary.commentCount` (252d53d). Drafts in `docs/contracts/` removed; `packages/gleaner_core` is the source of truth.
- 2026-12-04: Engine maps `commentCount` (dffd8c8, 61ac795). yt-dlp quirk: with --write-comments, `comment_count` becomes the fetched count, so the reap takes the total from comment page lines ("X/~Y") and falls back to `comment_count`. Engine signatures match core; ready for the first test run.
- 2026-12-04: Codex finished task 004: done. Report: team/reports/004.md
- 2026-12-04: Codex started task 005.
- 2026-12-04: Manager reviewed 004 (5b1f2b6): queue backoff 1, 2, 4 ... 60 min, network retries 3, 5 to 10 s spacing, engineBroken pauses all, restore turns running into waiting; settings with `originalLanguageOnly`, `FontMode`, `ThemeChoice`; history. Accepted.
- 2026-12-04: Codex finished task 005: done. Report: team/reports/005.md
- 2026-12-04: Codex started task 006.
- 2026-12-04: Manager reviewed 005 (7dd9415): 177 strings per language, scope, routes, prefs store, file export sink, share intent (receive_sharing_intent 1.9.0, Apache-2.0). Accepted. Engine engineer to swap the fake engine in `app/lib/services.dart`.
- 2026-12-04: Codex finished task 006: done. Report: team/reports/006.md
- 2026-12-04: Codex started task 007.
- 2026-12-04: D-020: long reaps on the phone. Manager added `ReapQueue.setHeld` (transient hold, test in queue_test.dart); Codex task 011 wires app lifecycle and wakelock.
- 2026-12-04: Manager reviewed 006 (0e448ac): home uses quickSummary then probe, video page reaps through the queue, share sheet probes, preset sheet; widget tests RTL/LTR. Accepted.
- 2026-12-04: Codex finished task 007: done. Report: team/reports/007.md
- 2026-12-04: Codex started task 008.
- 2026-12-04: Ahmed decided D-016: Digital Gleaner is GPL-3.0 (separate app from Digital Shadow, local protocol only). Manager added `LICENSE`, `NOTICE`, README section; task 009 About screen shows the licence; D-021 logged (no per-file headers, "or later" wording for Ahmed's review).
- 2026-12-04: Manager reviewed 007 (70771cb). Accepted with two follow-ups moved into task 011: the "latest 50" chip off must not list a whole channel (cap 500), and done items restored without a `Reap` must not open an empty result.
- 2026-12-04: Codex finished task 008: done. Report: team/reports/008.md
- 2026-12-04: Codex started task 009.
- 2026-12-04: Manager reviewed 008 (036a95d): result tabs, lazy lists, export sheet with sizes, history paths. Accepted. Follow-up task 012: export bytes are built on the UI thread at sheet open; move to `Isolate.run` (Full-preset packs can be large).
- 2026-12-04: Codex finished task 009: done. Report: team/reports/009.md
- 2026-12-04: Codex started task 010.
- 2026-12-04: Manager reviewed 009 (f50248f): advanced screen renders only from `engine.options` (no hard-coded ids), per-option consent for `sendsDataTo`, settings with update stages, About with GPL text and licences. Accepted. Owner name corrected to "Ahmed Modwi" in NOTICE, task 009 and strings (ca0198c, f543769).
- 2026-12-04: Codex finished task 010: done. Report: team/reports/010.md
- 2026-12-04: Codex started task 011.
- 2026-12-04: Manager reviewed 010 (35921c1): Windows CI analyzes and tests all packages, caches engine binaries by pins hash, fetches, bundles via CMake, verifies yt-dlp.exe, _internal and qjs.exe. Accepted. CI has not run yet (no push).
- 2026-12-04: Codex finished task 011: done. Report: team/reports/011.md
- 2026-12-04: Codex started task 012.
- 2026-12-04: Manager reviewed 011 (a0af9dc): lifecycle hold, wakelock_plus 1.8.2 (BSD-3-Clause), notices, collection page 50/500 limits, restored done items open from history. Accepted. Manager added a wakelock test hook to `DigitalGleanerApp` and wrote `app/test/flow_test.dart` (T-2).
- 2026-12-04: Codex finished task 012: done. Report: team/reports/012.md
- 2026-12-04: Testing mode (owner order). Codex 012 reviewed and accepted (5c0fd71).
- 2026-12-04: core: analyze 6 infos, tests 48/48. engine: 2 analyze errors and 1 test failure fixed (1759268), tests 94/94. ui: 6 test failures, all test timing, fixed (ab83ac2), tests 54/54. app: 3 test problems, all test-side, fixed (992fbb6), tests 5/5. No product code changed. Infos left: deprecated `material.dart` import (Flutter 3.47 moved Material to `material_ui`), not urgent.
- 2026-12-04: Windows bins fetched (yt-dlp 2026.11.23, QuickJS-ng v0.18.0, SHA checked). Windows debug build running.
- 2026-12-04: Windows smoke reap through the real app passed (1c50601): probe 14 s, reap 31 s, "Me at the zoo", `en` transcript, 100 comments, JSON/MD/CSV match the contract. Hang fixed first (D-026). CI green on 1c50601 (run 47350901424); phone APK is its `app-arm64-v8a-debug.apk` artifact.
- 2026-12-04: Ahmed: speed before size (D-028). Engine engineer has the speed task. Phone run adds A10 (no-JS path). Phone run waits on the ADB pairing code.
- 2026-12-04: Queued after the phone run: brand check of the Gleaner brand kit and screens against the Digital Shadow skill `library/DECISIONS.md` ("UI elements"; "No binary digits in UI elements": no 0/1 strings, bit lines or bit effects in the UI). Write a Codex task for each gap.
- 2026-12-04: Engine engineer hit its usage limit (resets 21:00 Dubai) mid speed task. Main session queued Codex task 013 to finish the no-JS-first path from its uncommitted diff and bundle Deno on Windows.
- 2026-12-04: Codex started task 013.
- 2026-12-04: Codex finished task 013: done. Report: team/reports/013.md
- 2026-12-04: Manager reviewed 013 (607db9a, 4b962d8): no-JS-first YouTube path with one JS retry, bundled Deno v2.9.8 on Windows. Accepted with fixes: no JS retry after network or unsupported-link errors; restored the privacy note in `create.dart`; removed the duplicate A10 row. Engine 101/101. Logged D-029, D-030.
- 2026-12-04: Engine engineer reviewed 013: no blockers; its finding 1 (no retry after network or unsupported link) was already fixed in f2dafbe. Logged D-031 (no batching in V1). Engine backlog, not urgent: fold the subtitle run into run 1 when the probe knows the track keys; skip the JS retry on about 0 comments; hash-check bundled deno.exe at start; `fetch_windows_bins` finds `deno.txt` through `Platform.script` (breaks from a snapshot).
- 2026-12-04: D-032: JS retry only when the no-JS info lists text that did not arrive. Engine 102/102.
- 2026-12-04: Engine backlog closed (f83b745, 4320a8b, c0a1729), reviewed. D-033: keep two runs per reap (fold measured slower); D-032 comment check fixed. Engine 103/103.
- 2026-12-04: Codex started task 014.
- 2026-12-04: Manager queued task 014 (brand UI elements: stepped buttons with key hints, cursor selection, corner ticks, stepped toggle, tabs with counts, typewriter, count-up banner, type-to-confirm, badges, no-binary test). Next in order: 015 Windows release zip, 016 accessibility and RTL, 017 user README.
- 2026-12-04: Owner rule: spend Codex quota, save Claude's. Queued 015-025 back to back; Codex reviews in batches (018, 025); manager reviews and pushes per batch. Runner set to reasoning effort high (takes effect on the next runner start).
- 2026-12-04: Codex finished task 014: failed. Report: team/reports/014.md
- 2026-12-04: Codex started task 015.
- 2026-12-05: Resumed after shutdown. Tasks 014 and 015 reset to ready (014 left partial UI changes). Runner restarted with reasoning effort high. Owner: let Codex finish the queue; save Claude usage.
- 2026-12-05: Codex started task 014.
- 2026-12-05: Codex finished task 014: done. Report: team/reports/014.md
- 2026-12-05: Codex started task 015.
- 2026-12-05: Codex finished task 015: done. Report: team/reports/015.md
- 2026-12-05: Codex started task 016.
- 2026-12-05: Codex finished task 016: done. Report: team/reports/016.md
- 2026-12-05: Codex started task 017.
- 2026-12-05: Codex finished task 017: done. Report: team/reports/017.md
- 2026-12-05: Codex started task 018.
- 2026-12-05: Codex finished task 018: done. Report: team/reports/018.md
- 2026-12-05: Codex started task 019.
- 2026-12-05: Codex finished task 019: done. Report: team/reports/019.md
- 2026-12-05: Codex started task 020.
- 2026-12-05: Codex finished task 020: done. Report: team/reports/020.md
- 2026-12-05: Codex started task 021.
- 2026-12-05: Codex finished task 021: failed. Report: team/reports/021.md
- 2026-12-05: Codex started task 022.
- 2026-12-05: Codex finished task 022: failed. Report: team/reports/022.md
- 2026-12-05: Codex started task 023.
- 2026-12-05: Codex finished task 023: failed. Report: team/reports/023.md
- 2026-12-05: Codex started task 024.
- 2026-12-05: Codex finished task 024: failed. Report: team/reports/024.md
- 2026-12-05: Codex started task 025.
- 2026-12-05: Codex finished task 025: failed. Report: team/reports/025.md
- 2026-12-05: Codex 5-hour limit hit (resets 20:18). Tasks 014-020 done. New runner team/agent-queue.sh: Codex first, Claude Sonnet fallback on Codex usage limit; stops if both fail. 021-025 requeued.
- 2026-12-05: Codex started task 021.
- 2026-12-05: Codex is out of quota; Sonnet runs task 021.
- 2026-12-05: Task 021 failed (Codex and fallback). Runner stopped; manager must check.
- 2026-12-05: Codex started task 021.
- 2026-12-05: Codex is out of quota; Sonnet runs task 021.
- 2026-12-05: Task 021 failed (Codex and fallback). Runner stopped; manager must check.
- 2026-12-05: Sonnet finished task 021: done. Report: team/reports/021.md
- 2026-12-05: Sonnet finished task 022: done. Report: team/reports/022.md
- 2026-12-05: Sonnet finished task 023: done. Report: team/reports/023.md
- 2026-12-05: Sonnet finished task 024: done. Report: team/reports/024.md
- 2026-12-05: Sonnet finished task 025: done. Report: team/reports/025.md
- 2026-12-05: Codex ran 014-020, then hit its usage limit; 021-025 failed under Codex and a Claude Sonnet worker finished them. Old `codex-queue.sh` runner stopped (owner rule 2026-12-05: Codex only through Codeg `team.mjs`). Manager batch check: core 59, engine 103, ui 127 + 44 goldens (tagged), app 10, all pass. Logged D-034, D-035. Open for a later task: queue completion banner blocked by an old failed item, collection membership lost on restart, TEAM.md and CONTRACTS.md out of date on updater and Deno, About `sourceUrl` empty and privacy text missing the update check (About goldens to regenerate), Android release signing and application id before F-Droid.
- 2026-12-05: Next fix batch: About `sourceUrl` = https://github.com/yrewke/digital-gleaner (main session). Android signing and application id: main session asks Ahmed.
- 2026-12-05: CI green on 6d6b15e (run 47527479072, new single test job). Artifacts: `digital-gleaner-windows-x64` (release zip, 79 MB) and `digital-gleaner-android-arm64-debug` (phone APK, 76 MB). Fixed: goldens file tagged as a whole so its Windows setUpAll skips on Linux.
- 2026-12-05: Phone install by Ahmed (sideload): old engine, TikTok fails, default icon, no splash. Engine engineer has the engine items; task 026 (icons, splash) planned for a worker. D-036.
- 2026-12-05: Codeg team for Gleaner set up (outside the repo, own port and Codex thread). Task 026 dispatches automatically after the Codex 5-hour reset (20:18 Dubai), with a 95% stop and handover. `codex-queue.sh` removed (D-037).
