Status: ready

# Task 010: bundle yt-dlp and QuickJS into the Windows build

Read `TEAM.md` and `docs/CONTRACTS.md` section 2 (engine decisions). You are the Codex worker. Work only in `.github/workflows/ci.yml`, `app/windows/CMakeLists.txt` and `app/.gitignore`.

If `packages/gleaner_engine/tool/fetch_windows_bins.dart` does not exist, stop at once and report that (the engine engineer writes it).

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code only. Do not run builds, `flutter test`, `flutter analyze` or the fetch script. Done means the files are written and should work in theory.

## Do

1. Read the fetch script's usage comment. It downloads a pinned `yt-dlp_win.zip` and `qjs.exe`, checks SHA-256 and unpacks into a folder given as an argument.
2. `app/windows/CMakeLists.txt`: install the folder `${CMAKE_CURRENT_SOURCE_DIR}/engine` (if it exists) into the bundle next to the executable as `engine/`, with the same `install(DIRECTORY ...)` pattern Flutter uses for `data`. The build must still succeed when the folder is missing (local developer builds).
3. `app/.gitignore`: ignore `windows/engine/`.
4. `.github/workflows/ci.yml`, Windows job, before `flutter build windows --debug`: in `packages/gleaner_engine` run `flutter pub get` and then `dart run tool/fetch_windows_bins.dart ../../app/windows/engine` (output: `yt-dlp.exe`, `_internal/`, `qjs.exe`; exit 1 on hash mismatch). Pins live in `packages/gleaner_engine/lib/src/pins.dart`; use that file's hash as the cache key. Cache the downloaded files with `actions/cache` keyed on the hash of the pins file the script uses. After the build, check that `app/build/windows/x64/runner/Debug/engine/` contains `yt-dlp.exe`, `_internal/` and `qjs.exe`, and fail the job otherwise.
5. Also add analyze and test steps for all packages to the Windows job, the same loop as the Android job, so Windows-only code paths are tested on Windows.

## Done when

- The three files are changed as above. Committed on `main` with message `ci: bundle yt-dlp and QuickJS into the Windows build`.

## Report

Short report in English (TEAM.md rule 8): changes, any assumption about the fetch script, anything left undone.
