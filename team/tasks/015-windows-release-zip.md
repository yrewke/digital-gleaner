Status: done

> Note: a run of this task was interrupted on 2026-12-04 when the laptop shut down. Partial uncommitted changes may exist in the working tree (check `git status` and `git diff`). Keep what is correct and finish the task.

# Task 015: Windows release zip from CI

Read `TEAM.md` first (Testing mode applies: you may run `flutter test` in `app/` and `packages/gleaner_ui`, one job at a time; no local Windows or Android builds). Report in English.

## Background

CI (`.github/workflows/ci.yml`, job `windows`) builds a debug app and uploads the raw `Debug/` folder. Users need a versioned release package. The app is GPL-3.0, and its version is in `app/pubspec.yaml` (`version:`). `app/windows/runner/resources/app_icon.ico` is still Flutter's default icon. `app/windows/runner/Runner.rc` still has Flutter's default metadata (`CompanyName "com.irewak"`).

## Do

1. **Release build in CI.** In the `windows` job, replace the debug build with `flutter build windows --release`. Keep the engine verify step, pointed at `Release/`.
2. **Zip artifact.** Pack `app/build/windows/x64/runner/Release/` into `digital-gleaner-<version>-windows-x64.zip`, where `<version>` is the `version:` from `app/pubspec.yaml` without the `+build` part. Read it in the workflow; do not hard-code it. Inside the zip:
   - the release folder, with `engine/` (`yt-dlp.exe`, `_internal/`, `deno.exe`, `deno-LICENSE.txt`, `qjs.exe`);
   - the repo `LICENSE` and `NOTICE`;
   - a `licenses/` folder copied from `packages/gleaner_engine/licenses/` and the font licences in `packages/gleaner_ui/assets/fonts/licenses/`.
   Upload it with `actions/upload-artifact` as `digital-gleaner-windows-x64`. Add a step that lists the zip and fails if any file above is missing.
3. **Metadata.** In `Runner.rc`, set `CompanyName` to `IREWAK`, `FileDescription` and `ProductName` to `Digital Gleaner`, `LegalCopyright` to `Copyright (C) 2026 Ahmed Modwi. GPL-3.0-or-later.` (match `NOTICE`; if `NOTICE` says GPL-3.0-only, use that), and `OriginalFilename` to the exe name. The version must come from the Flutter build (`FLUTTER_VERSION*`), as it does now.
4. **Icon.** Replace `app_icon.ico` with Gleaner's mark: the full pixel basket (`basketAt(3, null)` in `packages/gleaner_ui/lib/src/basket.dart`), ink `#EEF1F4` on bg `#05070A`, square pixels, no smoothing, sizes 16, 24, 32, 48, 64 and 256. Generate it with a small Dart script at `app/tool/make_icon.dart`, using only `dart:io` (PNG-in-ICO entries; zlib via `ZLibEncoder`), and commit both the script and the `.ico`. Use the same basket data the app uses; do not redraw it by hand.
5. **No publishing.** Do not create GitHub Releases or tags, and do not add any upload outside the workflow artifact. Publishing is Ahmed's call.

## Tests

- `app/test/icon_test.dart`: run the generator's pure function and check the ICO header, the six sizes, and that the 16 px image has the basket's pixel count in ink.
- `flutter test` in `app/` passes.
- You cannot run CI. Check the workflow YAML by reading it carefully. The manager checks the first CI run.

## Do not

- Do not touch `packages/gleaner_engine`, `packages/gleaner_core` or `docs/DECISIONS-LOG.md`.
- Do not add an installer (MSI or Inno Setup) in this task. Zip only.
- Never commit secrets, personal data or `*.log` files.

## Done when

The workflow builds a release, uploads the versioned zip with engine and licences, and fails when a file is missing. Metadata and icon are updated, and tests pass. Commit in small steps. Do not push. The report lists the zip contents the workflow expects.
