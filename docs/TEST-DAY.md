# Test day checklist (first run after tonight's mode)

Owner: the manager. Everything below was written without running it. Expect compile errors on the first pass and fix them in this order: core, engine, ui, app. Each step names who fixes what.

## 0. Before anything

- [ ] Close heavy apps; the laptop has 2 cores and 8 GB RAM. Never start the Android emulator.
- [ ] `git status` is clean on `main`; `git log --oneline | head` shows the last reviewed commit.
- [ ] The repo has no git remote yet, so CI has never run. Decide with Ahmed: create a private GitHub repo and push, so heavy builds run in Actions instead of on the laptop.

## 1. Pure Dart, laptop (fast)

Run in each folder, in this order; stop at the first failure and fix it before moving on.

```
cd packages/gleaner_core   && flutter pub get && flutter analyze && flutter test
cd packages/gleaner_engine && flutter pub get && flutter analyze && flutter test
cd packages/gleaner_ui     && flutter pub get && flutter analyze && flutter test
cd app                     && flutter pub get && flutter analyze && flutter test
```

- core failures: manager fixes, or a small Codex task. `test/contract_test.dart` is the manager's; a failure there means the contract and code disagree. Fix the code unless the contract is wrong; log any contract change in `docs/DECISIONS-LOG.md`.
- engine failures: engine engineer.
- ui and app failures: Codex task per area, or the manager for one-line fixes.
- `app/test/flow_test.dart` (manager) is the end-to-end check with the fake engine. It must pass before the phone run.

## 2. Windows app, laptop or CI

- [ ] `cd packages/gleaner_engine && dart run tool/fetch_windows_bins.dart ../../app/windows/engine` (downloads pinned yt-dlp_win.zip and qjs.exe, checks SHA-256).
- [ ] `cd app && flutter build windows --debug` (or let CI build it after the push).
- [ ] Run it: paste a YouTube link, reap Light, export JSON, MD and CSV, open the files.
- [ ] Settings: version shows 2026.11.23, no JS runtime warning. "Check for update" ends "up to date".

## 3. Android phone (TECNO CAMON 19 Neo, wireless ADB, one device)

- [ ] Engine spike first: `spikes/engine/TEST-PLAN.md` (engine engineer leads). This is the P0-B pass condition. If it fails, stop and report to Ahmed.
- [ ] Time the first start (Python unpack) and a repeat probe with `--cache-dir`.
- [ ] Then the app debug APK (CI artifact preferred): share a YouTube link from the YouTube app, reap Standard, check progress stages, result tabs, export.
- [ ] Long reap: Full preset on a video with 5k+ comments, switch to another app for 10 minutes, come back. Expected (D-020): the current video finished or is redone, the next one starts only after return.
- [ ] Check the 13 built stderr samples against real messages where possible (private, age gate, geo, 429).

## 4. After the run

- Log every fix that changed behaviour in `docs/DECISIONS-LOG.md`.
- Update `team/BOARD.md`: P0-B result, E-1 test result, T-1 and T-2 results.

## 5. Phone checklist for `feature/one-engine` (no ADB needed)

Install `digital-gleaner-one-engine.apk`. If Android refuses because of the signature, uninstall the old Gleaner first; that clears its history.

1. Open the app. Settings shows "أداة الحصاد" with version 2026.11.23. The first start may take some seconds.
2. TikTok: share a video with a few hundred comments to Gleaner, choose the full preset, reap. Expect details, transcript, comments with replies, and "X of Y".
3. YouTube: share a video, choose Standard, reap. Expect transcript and comments.
4. Cancel: start a full reap, press cancel while comments are counting. It must stop within about 2 seconds, and the next reap must start normally.
5. Cancel without a network: start a reap, turn on flight mode, press cancel. Same result. Turn flight mode off.
6. Save JSON, MD and CSV once, and open one of them.
7. Settings, check for an update. Expect a newer version and no error. Then repeat step 2.
8. Leave the app during a reap for a minute and come back. The queue continues.

If anything looks wrong: Settings, About, press Copy ("نسخ") under diagnostics, and paste the text into the chat. It holds versions, the phone's engine state and the last 20 reasons.
