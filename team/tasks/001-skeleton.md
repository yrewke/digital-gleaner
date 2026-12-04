Status: done


> Note (2026-12-04): a first run was interrupted. Partial work exists in `app/`, `packages/`, `.github/`, `README.md` and `analysis_options.yaml`. Check it, keep what is correct, finish the rest. Follow "Tonight's mode" in `TEAM.md`: write code and tests, do not run builds or tests.
# Task 001: repository skeleton and CI

Read `TEAM.md` first. You are the Codex worker. Work only in the paths listed here.

## Goal

Create the Flutter workspace described in `TEAM.md` under "Repository layout", so later tasks can add code to each package.

## Do

1. Create three Dart/Flutter packages with `flutter create --template=package`, or `--template=plugin` where a platform channel is needed:
   - `packages/gleaner_core/`: pure Dart, no Flutter dependency.
   - `packages/gleaner_engine/`: a Flutter plugin with Android and Windows platforms. Leave the platform code empty; the engine engineer fills it.
   - `packages/gleaner_ui/`: a Flutter package.
2. Create `app/` with `flutter create --platforms=android,windows --org com.irewak --project-name digital_gleaner`. Depend on the three packages by path.
3. Use one shared `analysis_options.yaml` at the root, based on `flutter_lints`. Add it to each package.
4. Give each package a placeholder public file and one passing test, so `flutter test` runs in each.
5. Add `.github/workflows/ci.yml`. On push and pull request, run analyze and tests for every package. Build a debug APK for Android (arm64 only) and a Windows debug build, and upload both as artifacts.
6. Add a root `README.md`: what the app is (one paragraph from `TEAM.md`), the layout, and how to run the tests.
7. Add a root `.gitignore` for Flutter, Android and Windows.

## Do not

- Do not touch `design/`, `team/` or `TEAM.md`.
- Do not add yt-dlp, youtubedl-android or any engine code.
- Do not start the Android emulator.

## Environment

- Flutter is at `C:\dev\flutter\bin\flutter`.
- For Android builds, set `JAVA_HOME=C:\Program Files\Android\Android Studio\jbr`.
- The laptop is weak. Run `flutter test` in each package. Skip local APK and Windows builds if they take more than 10 minutes; CI builds them.

## Done when

- `flutter test` passes in all three packages and in `app/`.
- `flutter analyze` shows no errors.
- All files are committed on branch `main` with a clear commit message.

## Report

End with a short report: what you created, the commands you ran and their results, and anything left undone.
