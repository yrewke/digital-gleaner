Status: ready

# Task 017: user docs, CHANGELOG, CONTRIBUTING, code docs

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` only in the projects you change, one job at a time. Do not run local Windows or Android builds, and never start the emulator. Report in English.

## Do

1. **README.md** (user-facing, English, short sentences). Sections: what Gleaner does (text only: title, description, chapters, transcripts, comments, live chat; exports JSON, Markdown and CSV); install on Windows (the CI zip `digital-gleaner-<version>-windows-x64.zip`: unzip, run `digital_gleaner.exe`) and on Android (APK, sideload; F-Droid later); privacy (no account, no tracking, nothing leaves the device except requests to the video site and the yt-dlp update check; options that send data to another service ask first); supported sites (whatever yt-dlp supports; tested: YouTube and TikTok); licence (GPL-3.0, link `LICENSE` and `NOTICE`); building from source (Flutter version from `.github/workflows/ci.yml`, `dart run tool/fetch_windows_bins.dart`). Check every claim against the code; do not promise anything the code does not do.
2. **README.ar.md**: the same content in Arabic. Write natural Arabic, not a word-for-word translation, and use Western digits. Link it from the top of README.md.
3. **CHANGELOG.md** in Keep a Changelog format, with an `Unreleased` section built from `git log` (group by Added, Changed, Fixed; user-visible changes only).
4. **CONTRIBUTING.md**: repo layout (`packages/gleaner_core`, `gleaner_engine`, `gleaner_ui`, `app`), how to run tests per package, the commit style used in `git log`, and the GPL-3.0 note: contributions are under the same licence.
5. **Code docs.** Add `///` doc comments to every public class and function in `packages/gleaner_core/lib` that lacks one. Keep each to one or two lines. Do not change code.

## Tests

`flutter analyze` in `packages/gleaner_core` stays clean. Every link in the Markdown files points to a file that exists.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent, unless the test is wrong (say why in the report).
- Do not change `docs/DECISIONS-LOG.md`. List any decision in the report under "Decisions for the log"; the manager logs it.
- Do not change product scope: Gleaner is text only (no media download).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
