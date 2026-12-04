Status: done

# Task 013: finish the no-JS-first YouTube path and bundle Deno on Windows

Read `TEAM.md` first (Testing mode applies: you may run `flutter test` for `packages/gleaner_engine` only, one job at a time). Report in English.

## Background

The engine engineer (a Claude session) started this work and ran out of usage before finishing. Its uncommitted changes are in your working tree:
- `packages/gleaner_engine/lib/src/args.dart`
- `packages/gleaner_engine/lib/src/engine.dart`
- `packages/gleaner_engine/lib/src/parse.dart`
- `packages/gleaner_engine/test/args_test.dart`

Read the diff first (`git diff`). Its measurements on 2026-12-04 (Light reap, 3 videos x 2 runs, median): no JS 21 s, Deno 30 s, Node 33 s, QuickJS 64 s. Owner decision D-028: reap speed comes before app size. With `player_skip=js`, YouTube still returns title, description, chapters, captions and comments; only media formats are lost, and Gleaner never downloads media.

## Do

1. **Finish no-JS first.** Every YouTube probe and reap first runs with `player_skip=js` and no JS runtime. Put all YouTube extractor args in ONE `--extractor-args youtube:...` value (a second value replaces the first; `youtubeArgs()` in `args.dart` does this). If the no-JS run fails, or returns no captions where the video has them, or returns no comments when comments were asked, retry once with the JS runtime. Record which path succeeded in the reap result (a field or warning that already exists in `gleaner_core`, or a log line; do not change `gleaner_core` public API without writing why in your report).
2. **Windows runtime: Deno first.** Deno measured fastest. Bundle the official Deno Windows x64 release next to yt-dlp, the same way `qjs.exe` is bundled: pin the version and SHA-256 in `pins.dart` and in the CI fetch step (`.github/workflows/ci.yml`, task 010's bundling), and add Deno's MIT licence to `packages/gleaner_engine/licenses/`. Order: bundled Deno, then a system Deno, then QuickJS as the last fallback. Android stays as is (QuickJS in youtubedl-android).
3. **Tests.** Extend `args_test.dart` and add engine tests for the no-JS-then-retry logic with the existing fakes. Run `flutter test` in `packages/gleaner_engine` and make it pass.
4. Commit with clear messages, in small steps. Do not push; the manager reviews and pushes.

## Do not

- Do not touch `packages/gleaner_ui`, `app/` screens or `docs/DECISIONS-LOG.md` (the manager logs decisions from your report).
- Do not start the emulator or any Android build. Do not run the Windows app build.
- Never commit secrets, personal data or `*.log` files.

## Done when

- The no-JS-first path and the retry are implemented and tested.
- Deno is pinned, fetched by CI with a SHA check, bundled and licensed.
- `flutter test` passes in `packages/gleaner_engine`.

## Report

What you changed, test results, and any decision you had to make, with the reason.
